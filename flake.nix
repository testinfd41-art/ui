{
  description = "Nixos";
  inputs = {
    nixpkgs = {
      url = "nixpkgs/nixos-26.11";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia/cachix";
    };

    luciole = {
      url = "github:noctalia-dev/luciole/cachix";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      noctalia,
      ...
    }:
    {
      nixosConfigurations.dope-nixos = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs noctalia; };
        modules = [
          ./configuration.nix
          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "backup";
              extraSpecialArgs = { inherit inputs noctalia; };
              users.chris = {
                imports = [
                  ./home.nix
                  noctalia.homeModules.default
                ];
              };
            };
          }
        ];
      };
    };
}
