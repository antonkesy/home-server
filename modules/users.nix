{ settings, ... }:

{
  users.groups.${settings.group} = { };

  users.users.${settings.user} = {
    isNormalUser = true;
    # pi-hole's files are owned by this uid
    uid = 1000;
    extraGroups = [
      "wheel"
      settings.group
    ];
    # `just ssh-key` on a workstation makes one; verify login, then
    # PasswordAuthentication = false in ssh.nix
    openssh.authorizedKeys.keys = settings.sshKeys;
  };

  # wheel's sudo asks no password; with the password ssh login still on, that
  # password is root
  security.sudo.wheelNeedsPassword = false;
}
