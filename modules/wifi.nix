{ pkgs, settings, ... }:

let
  inherit (settings) lan wifi;
  # psk=<passphrase>, from `just wifi-psk`; never in the store
  secrets = "/var/lib/wifi/secrets";
in
{
  # wpa_supplicant joins on whichever wireless card shows up; dhcpcd, already
  # on for every interface, takes the lease once it is associated. a cable
  # still works alongside, with dhcpcd preferring it
  networking.wireless = {
    enable = true;
    secretsFile = secrets;
    networks.${wifi.ssid} = {
      pskRaw = "ext:psk";
      # look for a better access point while connected: every 5 minutes, every
      # 30 seconds below -65 dBm. nixos's default is once an hour on a good
      # signal, so a router restart can leave lab on a strong but slow 2.4 GHz
      extraConfig = ''
        bgscan="simple:30:-65:300"
      '';
    };
    # the regulatory domain; without it the 5 GHz channels are mostly off
    extraConfig = "country=${wifi.country}";
  };

  # power save is the kernel's default for a wireless card: it dozes between
  # beacons, which put ~100 ms on every reply to lab against ~18 ms to the
  # router, and irc clients timed out on their pings. a server is never idle
  # enough for that to pay off
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", ENV{DEVTYPE}=="wlan", RUN+="${pkgs.iw}/bin/iw dev $name set power_save off"
  '';

  # the hardened unit bind-mounts the file and will not start without it. an
  # empty one until `just wifi-psk`: the network is skipped, the daemon stays
  # up. readable by its group, since the daemon runs as wpa_supplicant. here
  # rather than tmpfiles, which a first switch does not order before this
  systemd.services.wpa_supplicant.serviceConfig = {
    ExecStartPre = [
      "+${pkgs.writeShellScript "wifi-secrets" ''
        [ -e ${secrets} ] || ${pkgs.coreutils}/bin/install -D -m 0640 -g wpa_supplicant /dev/null ${secrets}
      ''}"
    ];
    # it rejoins a dropped network by itself, but the unit does not come back
    # when the daemon dies, and without a cable lab is then off the LAN and
    # the tailnet until someone is at the console
    Restart = "always";
    RestartSec = 5;
  };

  # a wedged card or driver can stay associated while nothing gets through,
  # which wpa_supplicant never notices. five minutes without the router
  # restarts it; with a cable plugged in the router answers over that
  systemd.services.wifi-watchdog = {
    wantedBy = [ "multi-user.target" ];
    after = [ "wpa_supplicant.service" ];
    path = with pkgs; [
      iputils
      systemd
    ];
    serviceConfig.Restart = "always";
    script = ''
      misses=0
      while sleep 60; do
        if ping -q -c 3 -W 2 ${lan.router} >/dev/null; then
          misses=0
          continue
        fi
        misses=$((misses + 1))
        if [ "$misses" -ge 5 ]; then
          echo "no reply from ${lan.router} for $misses minutes, restarting wpa_supplicant"
          systemctl restart wpa_supplicant.service
          misses=0
        fi
      done
    '';
  };
}
