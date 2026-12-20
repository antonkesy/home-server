{
  config,
  lib,
  settings,
  ...
}:

let
  inherit (settings) domain subdomains ports;
  fqdn = name: "${subdomains.${name}}.${domain}";

  # HOSTINGER_API_TOKEN=..., from `just acme-token`; hPanel > Account > API
  tokenFile = "/var/lib/acme/hostinger.env";

  # every subdomain but nextcloud, the overview and gamja, which are their own
  # nginx vhosts (modules/nextcloud.nix, modules/overview.nix, modules/soju.nix)
  # and only need the certificate
  proxied = lib.removeAttrs subdomains [
    "nextcloud"
    "overview"
    "gamja"
  ];
  unknown = lib.subtractLists (lib.attrNames ports) (lib.attrNames proxied);

  vhost = name: {
    useACMEHost = domain;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString ports.${name}}";
      # home assistant, jellyfin, audiobookshelf, immich and paperless all
      # push over a websocket
      proxyWebsockets = true;
      extraConfig = ''
        # LAN only; immich takes whole videos in one request
        client_max_body_size 0;
        proxy_request_buffering off;
        # upstream immich and jellyfin; the recommended 60s cuts a long upload
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
      '';
    };
  };
in
{
  assertions = [
    {
      assertion = unknown == [ ];
      message = "settings.subdomains: no port for ${lib.concatStringsSep ", " unknown}";
    }
  ];

  # one wildcard instead of a certificate per name: nothing has to be reachable
  # from the internet, and the names stay out of the certificate logs
  security.acme = {
    acceptTerms = true;
    defaults.email = settings.adminEmail;
    certs.${domain} = {
      domain = "*.${domain}";
      dnsProvider = "hostinger";
      environmentFile = tokenFile;
      group = config.services.nginx.group;
      # lego waits until every resolver in resolv.conf sees the record, and the
      # one the router's dhcp adds there never answers for lab; one public
      # resolver instead
      dnsResolver = "${builtins.head settings.upstreamDns}:53";
    };
  };

  # until the token is there nginx serves the module's self-signed stand-in, and
  # the order is skipped rather than failing every switch
  systemd.services."acme-order-renew-${domain}" = {
    unitConfig.ConditionPathExists = tokenFile;
    # lego's 60s default is shorter than hostinger takes to put a new record on
    # its nameservers; the order then fails with the record still unseen
    environment = {
      HOSTINGER_PROPAGATION_TIMEOUT = "900";
      HOSTINGER_POLLING_INTERVAL = "15";
    };
  };

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    recommendedOptimisation = true;
    recommendedGzipSettings = true;

    # merged, not `//`: that would replace pi-hole's whole vhost with the
    # redirect alone, dropping its proxy and certificate
    virtualHosts = lib.mkMerge [
      (lib.mapAttrs' (name: _: lib.nameValuePair (fqdn name) (vhost name)) proxied)
      {
        ${fqdn "pihole"}.locations."= /".return = "302 /admin/";

        # http://lab and anything else not named above lands on the overview;
        # https for an unknown name is refused at the handshake
        "_" = {
          default = true;
          rejectSSL = true;
          locations."/".return = "302 https://${fqdn "overview"}";
        };
      }
    ];
  };

  # pi-hole serves /etc/hosts to the LAN (modules/networking.nix), so this is
  # all the DNS there is; the public zone never names lab
  networking.hosts.${settings.lan.address} = map fqdn (lib.attrNames subdomains);
}
