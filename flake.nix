{
  description = "NixOS 26.11 bare-metal AI Agents, PhD Research & Local LLM workstation for HP 255 G9 (Ryzen 5 5625U / Vega 7 / 16GB Dual-Channel / 256GB Phison E13)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, ... }@inputs:
    let
      system = "x86_64-linux";

      # Customize these 4 fields if desired before running nixos-install
      userConfig = {
        username = "tanvir";
        fullName = "Tanvir Ahmed Khan";
        email = "tanvir@example.com"; # Update to your Git / academic email
        hostname = "hp255g9";
        timeZone = "Asia/Dhaka";
        locale = "en_US.UTF-8";
      };
    in
    {
      nixosConfigurations.${userConfig.hostname} = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs userConfig; };
        modules = [
          disko.nixosModules.disko
          ./hosts/hp255g9/disko.nix
          ./hosts/hp255g9/hardware.nix
          ./hosts/hp255g9/configuration.nix

          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "hm-backup";
              extraSpecialArgs = { inherit inputs userConfig; };
              users.${userConfig.username} = import ./home/home.nix;
            };
          }
        ];
      };
    };
}
