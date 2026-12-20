{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

# forgejo, the git forge, at https://<subdomain>.<domain>, with actions run by
# a forgejo-runner on lab. the database is the host postgres, the state
# (avatars, attachments, packages, actions logs, the search index) stays on
# the SSD, and the repositories and lfs objects live on the array

let
  cfg = config.services.forgejo;
  fcfg = settings.forgejo;
  inherit (settings) domain subdomains ports;
  host = "${subdomains.forgejo}.${domain}";
  local = "http://127.0.0.1:${toString ports.forgejo}";

  repositories = "${fcfg.dir}/repositories";
  lfs = "${fcfg.dir}/lfs";

  # gen-secrets writes it (modules/secrets.nix); root only
  adminPass = "${cfg.stateDir}/admin-pass";
  # the runner's uuid and token, from forgejo-setup; root only, read by the
  # runner through LoadCredential
  runnerCreds = "${cfg.stateDir}/runner";
  runnerName = config.networking.hostName;

  # "HH:MM" as a five-field cron line
  dailyAt =
    time:
    let
      parts = map lib.toIntBase10 (lib.splitString ":" time);
    in
    "${toString (lib.elemAt parts 1)} ${toString (lib.elemAt parts 0)} * * *";

  # the cli as the service runs it: same config, same database login.
  # `sudo forgejo-admin admin user list`, say
  forgejoCli = pkgs.writeShellScriptBin "forgejo-admin" ''
    exec ${lib.getExe' pkgs.util-linux "runuser"} -u ${cfg.user} -- \
      env FORGEJO_WORK_DIR=${cfg.stateDir} FORGEJO_CUSTOM=${cfg.customDir} \
      ${lib.getExe cfg.package} --config ${cfg.customDir}/conf/app.ini "$@"
  '';
in
{
  services.forgejo = {
    enable = true;
    # the host postgres, over its socket, as the forgejo role; lab-backup dumps it
    database.type = "postgres";
    repositoryRoot = repositories;
    lfs = {
      enable = true;
      contentDir = lfs;
    };

    settings = {
      DEFAULT.APP_NAME = "lab";
      server = {
        DOMAIN = host;
        ROOT_URL = "https://${host}/";
        HTTP_ADDR = "0.0.0.0";
        HTTP_PORT = ports.forgejo;
        # git over lab's own sshd: forgejo@<host>:<owner>/<repo>.git. forgejo
        # writes the keys into ~forgejo/.ssh/authorized_keys itself
        SSH_DOMAIN = host;
        SSH_PORT = ports.ssh;
      };
      # one user; an account is made by the admin, not by signing up
      service.DISABLE_REGISTRATION = true;
      # the repositories wake the array: a health check (git fsck) every
      # midnight, and a mirror is fetched whenever its interval is up. both
      # into the window the disks are awake for anyway; a mirror then syncs
      # once a day, and a push mirror on every push as well
      "cron.repo_health_check".SCHEDULE = dailyAt fcfg.repoJobsAt;
      "cron.update_mirrors".SCHEDULE = dailyAt fcfg.repoJobsAt;
      actions.ENABLED = true;
    };
  };

  # the forgejo module's tmpfiles rules also name the two directories on the
  # array; with the array not mounted yet they leave empty ones under the
  # mount point, hidden once it is. this makes the real ones, and forgejo
  # waits for the mount, so it never writes a repository to the SSD
  systemd.services.forgejo-storage-dirs = {
    description = "create the forgejo directories on the storage array";
    requiredBy = [ "forgejo.service" ];
    before = [ "forgejo.service" ];
    unitConfig.RequiresMountsFor = [ fcfg.dir ];
    path = with pkgs; [
      acl
      coreutils
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    # not a share: forgejo alone reads it, so neither the lab group nor the
    # array's default ACL (modules/storage.nix) applies
    script = ''
      set -euo pipefail

      dirs=(${
        lib.escapeShellArgs [
          fcfg.dir
          repositories
          lfs
        ]
      })
      install -d -o ${cfg.user} -g ${cfg.group} -m 0750 "''${dirs[@]}"
      # made under the array's root, they inherit its default ACL
      setfacl -b "''${dirs[@]}"
    '';
  };

  systemd.services.forgejo.unitConfig.RequiresMountsFor = [ fcfg.dir ];

  environment.systemPackages = [ forgejoCli ];

  # the admin and the runner's registration live in the database, so
  # reconciled on every boot, like immich-setup and bookorbit-setup
  systemd.services.forgejo-setup = {
    description = "create the forgejo admin and register the runner";
    wantedBy = [ "multi-user.target" ];
    requires = [ "forgejo.service" ];
    # Type=notify: it is up once it answers
    after = [ "forgejo.service" ];
    path = with pkgs; [
      coreutils
      curl
      gawk
      gnugrep
      jq
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      set -euo pipefail

      fj=${lib.getExe forgejoCli}
      user=${lib.escapeShellArg settings.user}
      password=$(cat ${adminPass})

      if $fj admin user list --admin | awk 'NR > 1 { print $2 }' | grep -qx "$user"; then
        echo "admin $user exists"
      else
        $fj admin user create --admin --username "$user" \
          --email ${lib.escapeShellArg settings.adminEmail} \
          --password "$password" --must-change-password=false
      fi

      # a uuid and token pair, made once; restored with the database
      if [ -s ${runnerCreds}/uuid ] && [ -s ${runnerCreds}/token ]; then
        echo "runner already registered"
        exit 0
      fi
      name="runner-setup-$(date +%s)"
      token=$($fj admin user generate-access-token --username "$user" \
        --token-name "$name" --scopes write:admin --raw)
      reply=$(curl -fsS -X POST ${local}/api/v1/admin/actions/runners \
        -H "Authorization: token $token" -H 'Content-Type: application/json' \
        --data ${
          lib.escapeShellArg (
            builtins.toJSON {
              name = runnerName;
              ephemeral = false;
            }
          )
        })
      install -d -m 0700 ${runnerCreds}
      jq -r .uuid <<<"$reply" | install -m 0600 /dev/stdin ${runnerCreds}/uuid
      jq -r .token <<<"$reply" | install -m 0600 /dev/stdin ${runnerCreds}/token
      # only for this; token endpoints take the password, not a token
      curl -fsS -o /dev/null -X DELETE -u "$user:$password" \
        "${local}/api/v1/users/$user/tokens/$name" ||
        echo "could not delete the setup token $name; Settings > Applications lists it" >&2
      echo "registered runner ${runnerName}"
    '';
  };

  # actions jobs in podman containers (modules/pihole.nix enables podman).
  # the runner reaches the podman socket through the podman group, which is
  # root on lab; the jobs themselves do not get the socket
  services.forgejo-runner.instances.${runnerName} = {
    enable = true;
    settings = {
      runner = {
        inherit (fcfg.runner) capacity labels;
      };
      server.connections.default = {
        url = local;
        uuid = "@UUID@";
      };
      container = {
        # not mounted into the jobs
        docker_host = "-";
        # the forge's name resolves through pi-hole only, and a job container
        # asks the public resolvers lab itself uses; checkout clones from it
        options = "--add-host=${host}:${settings.lan.address}";
      };
    };
    secrets.server.connections.default.token_url = "${runnerCreds}/token";
  };

  systemd.services."forgejo-runner-${runnerName}" =
    let
      instance = config.services.forgejo-runner.instances.${runnerName};
    in
    {
      requires = [ "forgejo-setup.service" ];
      after = [ "forgejo-setup.service" ];
      environment.DOCKER_HOST = "unix:///run/podman/podman.sock";
      # the module takes the token from a file but the uuid only inline, so
      # it is put into a copy of the config; the nixos test does the same
      preStart = ''
        install -m 0600 ${instance.configFile} ./config.yaml
        ${lib.getExe pkgs.replace-secret} @UUID@ "$CREDENTIALS_DIRECTORY/uuid" ./config.yaml
      '';
      serviceConfig = {
        ExecStart = lib.mkForce "${lib.getExe config.services.forgejo-runner.package} daemon --config ./config.yaml";
        LoadCredential = [ "uuid:${runnerCreds}/uuid" ];
      };
    };
}
