{
  config,
  settings,
  ...
}:

let
  scfg = settings.speedtestTracker;
  port = settings.ports.speedtestTracker;
  stateDir = "/var/lib/speedtest-tracker";
  # APP_KEY and ADMIN_PASSWORD, from gen-secrets (modules/secrets.nix)
  secretsEnv = "${stateDir}/speedtest-tracker.env";
  url = "https://${settings.subdomains.speedtestTracker}.${settings.domain}";
  uid = toString config.users.users.${settings.user}.uid;
in
{
  # the container runs as ak and keeps everything, the sqlite database with
  # every result included, in /config; the secrets next to it stay root's,
  # podman reads them
  systemd.tmpfiles.rules = [
    "d ${stateDir} 0755 root root -"
    "d ${stateDir}/config 0750 ${uid} ${uid} -"
  ];

  virtualisation.oci-containers.containers.speedtest-tracker = {
    inherit (scfg) image;

    environment = {
      PUID = uid;
      PGID = uid;
      DB_CONNECTION = "sqlite";
      # links and assets; behind nginx (modules/proxy.nix)
      APP_URL = url;
      ASSET_URL = url;
      # stored in utc, shown in lab's time
      DISPLAY_TIMEZONE = config.time.timeZone;
      SPEEDTEST_SCHEDULE = scfg.schedule;
      # results are a row each; kept for good
      PRUNE_RESULTS_OLDER_THAN = "0";
      # the first account, read on the first start only; the password is
      # in the env file
      ADMIN_NAME = settings.user;
      ADMIN_EMAIL = settings.adminEmail;
    };
    environmentFiles = [ secretsEnv ];

    volumes = [ "${stateDir}/config:/config" ];

    ports = [ "${toString port}:80/tcp" ];
  };
}
