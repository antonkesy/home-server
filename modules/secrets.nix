{ pkgs, ... }:

let
  users = [
    "nextcloud-admin.service"
    "paperless-scheduler.service"
    "paperless-web.service"
    "paperless-consumer.service"
    "paperless-task-queue.service"
    "podman-pihole.service"
    "podman-bookorbit.service"
    "bookorbit-setup.service"
    "immich-setup.service"
    "soju-setup.service"
    "forgejo-setup.service"
    "uptime-kuma-setup.service"
    "podman-speedtest-tracker.service"
    "podman-borg-ui.service"
  ];
in
{
  # on switch, not in `just install`: a rebuild must not depend on a recipe
  systemd.services.gen-secrets = {
    wantedBy = [ "multi-user.target" ];
    # requiredBy too: these start before multi-user.target is reached
    requiredBy = users;
    before = users;
    path = with pkgs; [ coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail

      # fixed-size read: `head -c` upstream of a pipe trips pipefail on SIGPIPE
      pw() {
        LC_ALL=C head -c 4096 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-32
      }

      # bookorbit's setup rejects a password without a digit, an upper and a
      # lower case letter; 32 random alphanumerics miss one about 1 in 250
      mixed() {
        local p
        while p=$(pw); ! [[ $p == *[0-9]* && $p == *[a-z]* && $p == *[A-Z]* ]]; do :; done
        printf '%s' "$p"
      }

      ensure() {
        [ -s "$1" ] && return 0
        [ -d "$(dirname "$1")" ] || install -d -m 0755 "$(dirname "$1")"
        printf '%s' "$2" | install -m 0600 /dev/stdin "$1"
        echo "generated $1"
      }

      ensure /var/lib/nextcloud/admin-pass "$(pw)"
      ensure /var/lib/paperless/admin-pass "$(pw)"
      ensure /var/lib/immich/admin-pass "$(pw)"
      ensure /var/lib/soju/admin-pass "$(pw)"
      ensure /var/lib/forgejo/admin-pass "$(pw)"
      # the offsite disks' borg passphrase, typed into borg ui when a disk's
      # repo is made (modules/offsite.nix); without it the disks cannot be
      # read: `just passwords` prints it
      ensure /var/lib/offsite/passphrase "$(pw)"
      # borg ui's admin, for the first login only: borg ui asks for a new one
      ensure /var/lib/offsite/borg-ui.env "INITIAL_ADMIN_PASSWORD=$(pw)"
      # under private/: uptime kuma runs as a DynamicUser (modules/uptime-kuma.nix)
      ensure /var/lib/private/uptime-kuma/admin-pass "$(pw)"
      # laravel's key is 32 random bytes, base64 with a prefix; the password
      # sets up the first account (modules/speedtest-tracker.nix)
      ensure /var/lib/speedtest-tracker/admin-pass "$(pw)"
      ensure /var/lib/speedtest-tracker/speedtest-tracker.env "$(printf 'APP_KEY=base64:%s\nADMIN_PASSWORD=%s\n' \
        "$(head -c 32 /dev/urandom | base64)" "$(cat /var/lib/speedtest-tracker/admin-pass)")"
      ensure /var/lib/pihole/pihole.env "FTLCONF_webserver_api_password=$(pw)"
      ensure /var/lib/bookorbit/admin-pass "$(mixed)"
      # the setup token gates the first account (modules/bookorbit.nix)
      ensure /var/lib/bookorbit/bookorbit.env "$(printf '%s=%s\n' \
        JWT_SECRET "$(pw)" PODCAST_ENCRYPTION_KEY "$(pw)" SETUP_BOOTSTRAP_TOKEN "$(pw)")"
    '';
  };
}
