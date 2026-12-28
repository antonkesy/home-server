{ settings, ... }:

let
  mcfg = settings.microbin;
in
{
  # no login: whoever is on the LAN or the tailnet reads, edits and deletes
  # every paste. only /admin asks for one, admin with the password from
  # gen-secrets (modules/secrets.nix), in place of upstream's published default
  services.microbin = {
    enable = true;
    passwordFile = "/var/lib/private/microbin/microbin.env";
    settings = {
      MICROBIN_PORT = settings.ports.microbin;
      # the links it hands out; behind nginx (modules/proxy.nix)
      MICROBIN_PUBLIC_PATH = "https://${settings.subdomains.microbin}.${settings.domain}";
      # a DynamicUser: really /var/lib/private/microbin
      MICROBIN_DATA_DIR = "/var/lib/microbin";
      # kept until deleted, unless the paste says otherwise. upstream: a day,
      # at most a week, and anything not opened for 90 days is dropped
      MICROBIN_ETERNAL_PASTA = true;
      MICROBIN_DEFAULT_EXPIRY = mcfg.defaultExpiry;
      MICROBIN_MAX_EXPIRY = "never";
      MICROBIN_GC_DAYS = 0;
      MICROBIN_MAX_FILE_SIZE_UNENCRYPTED_MB = mcfg.maxFileMB;
      MICROBIN_MAX_FILE_SIZE_ENCRYPTED_MB = mcfg.maxFileMB;
      # a code on each paste, for the phone
      MICROBIN_QR = true;
      MICROBIN_HIDE_FOOTER = true;
      # asks upstream's server on every visit to /admin otherwise
      MICROBIN_DISABLE_UPDATE_CHECKING = true;
    };
  };
}
