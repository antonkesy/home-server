{
  description = "Home Server NixOS Configuration";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # the scanner's web ui (modules/yass.nix)
  inputs.yass.url = "github:antonkesy/YASS";
  inputs.yass.inputs.nixpkgs.follows = "nixpkgs";

  # what stays out of the repo: private.nix and hardware-configuration.nix. this
  # is the template; the Justfile overrides it with the real directory
  inputs.private.url = "path:./private.example";
  inputs.private.flake = false;

  outputs =
    {
      nixpkgs,
      yass,
      private,
      ...
    }:
    let
      system = "x86_64-linux";
      settings = import ./settings.nix { private = privateSettings; };
      privateSettings = import "${private}/private.nix";

      homeServer = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit settings yass; };
        modules = [
          ./configuration.nix
          "${private}/hardware-configuration.nix"
          # a bare nixos-rebuild, without the Justfile's override
          (nixpkgs.lib.optionalAttrs (privateSettings.example or false) {
            system.preSwitchChecks.privateSettings = ''
              echo "built with private.example, not the real settings; use just switch" >&2
              exit 1
            '';
          })
        ];
      };
    in
    {
      nixosConfigurations = {
        home-server = homeServer;
        ${settings.hostName} = homeServer; # bare `nixos-rebuild --flake .`
      };

      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-tree;

      checks.${system}.system = homeServer.config.system.build.toplevel;
    };
}
