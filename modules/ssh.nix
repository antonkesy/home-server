{ settings, ... }:

{
  programs.ssh = {
    startAgent = true;
    extraConfig = ''
      Host *
        AddKeysToAgent yes
    '';
  };

  services.openssh = {
    enable = true;
    ports = [ settings.ports.ssh ];
    settings = {
      PermitRootLogin = "no";
      # until a key is in authorized_keys
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      MaxAuthTries = 3;
    };
  };
}
