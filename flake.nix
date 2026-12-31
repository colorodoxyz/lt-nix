{
  description = "";

  inputs = {
    nixpkgs = {
      url = "github:nixos/nixpkgs?ref=nixos-26.11";
    };

    nixpkgs-unstable = {
      url = "github:nixos/nixpkgs?ref=nixos-unstable";
    };

    rustlings-nix = {
      url = "github:colorodoxyz/rustlings-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    cc = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    opencode = {
      url = "github:anomalyco/opencode";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    piss.url = "git+file:/nix/persist/bonsai/chumbawumba";
  };

  outputs =
    inputs@{
      nixpkgs,
      nixpkgs-unstable,
      rustlings-nix,
      impermanence,
      home-manager,
      sops-nix,
      cc,
      opencode,
      ...
    }:
    {
      nixosConfigurations = {
        wumbo = nixpkgs.lib.nixosSystem rec {
          system = "x86_64-linux";

          specialArgs = {
            inherit inputs system;

            pkgs-unstable = import nixpkgs-unstable {
              inherit system;
              config.allowUnfree = true;
            };
          };

          modules = [
            sops-nix.nixosModules.sops
            impermanence.nixosModules.impermanence
            ./configuration.nix
            home-manager.nixosModules.home-manager
            {
              home-manager = {
                backupFileExtension = "hm-backup";
                useGlobalPkgs = true;
                useUserPackages = true;
                users.gromit = { ... }: {
                  imports = [
                    ./home-manager/home.nix
                    ./home-manager/waybar.nix
                    ./home-manager/strix-client.nix
                  ];
                  programs.strix-client = {
                    host = "strix.tail7383a.ts.net";
                    lemonadeKeyFile = "/run/secrets/lemonade_api_key";
                    cogneePasswordFile = "/run/secrets/cognee_default_password";
                  };
                };
              };
              # import ./home.nix;
            }
            (import ./overlays.nix {
              inherit cc opencode rustlings-nix;
            })
          ];
        };
      };
    };
}
