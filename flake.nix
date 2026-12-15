{
  description = "AtomicMegaNerd's NixOS Flake";
  inputs = {
    # NOTE: We standardize on nixos-unstable as the single package source for all systems.
    # It is only a few days behind nixpkgs-unstable but benefits from more Hydra testing.
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    pre-commit-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      pre-commit-hooks,
      home-manager,
      nix-darwin,
      agenix,
      microvm,
      catppuccin,
      fenix,
      rex,
      ...
    }:
    let
      # - x86_64-linux for blahaj
      # - aarch64-darwin for Schooner
      # - aarch64-linux for Docker Sandbox running on Schooner
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      # Home Manager runs as a module of each host's system manager (NixOS / nix-darwin)
      # instead of standalone. The shared wrapper imports the right Home Manager module for
      # the host's system, wires the common user modules in as sharedModules, and each host
      # points its rcd user config at the wrapper.
      mkHomeManager =
        {
          system,
          confPath,
        }:
        let
          hmModule =
            if nixpkgs.lib.hasSuffix "-darwin" system then
              home-manager.darwinModules.home-manager
            else
              home-manager.nixosModules.home-manager;
        in
        {
          imports = [ hmModule ];
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            sharedModules = [
              ./nix/options.nix
              catppuccin.homeModules.catppuccin
              agenix.homeManagerModules.default
              rex.homeManagerModules.default
              { home.packages = [ agenix.packages.${system}.default ]; }
            ];
            users.rcd.imports = [ ./nix/hosts/${confPath} ];
          };
        };

      mkPreCommit = import ./nix/pre-commit.nix {
        inherit (nixpkgs) lib;
        inherit pre-commit-hooks;
      };

      preCommitBySystem = forAllSystems mkPreCommit;

    in
    {
      formatter = forAllSystems (system: preCommitBySystem.${system}.formatter);

      # nvim plugin build tools (treesitter parsers, blink.cmp native fuzzy)
      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          toolchain = fenix.packages.${system}.stable.withComponents [
            "cargo"
            "rustc"
          ];
          preCommit = preCommitBySystem.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.gcc
              pkgs.tree-sitter
              pkgs.luajit
              toolchain
            ]
            ++ preCommit.enabledPackages;
            inherit (preCommit) shellHook;
          };
        }
      );

      nixosConfigurations = {
        # m910q i5 6500T Home Server
        blahaj = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [
            ./nix/hosts/blahaj/configuration.nix
            agenix.nixosModules.default

            # Here we run a microVM on blahaj for the forgejo CI/CD runner.
            microvm.nixosModules.host
            ./nix/hosts/blahaj/forgejo-runner.nix

            # Home Manager configures the rcd user as part of the NixOS system.
            (mkHomeManager {
              system = "x86_64-linux";
              confPath = "blahaj/rcd.nix";
            })
          ];
        };
      };

      darwinConfigurations = {
        # M4 MacBook Air
        Schooner = nix-darwin.lib.darwinSystem {
          modules = [
            ./nix/hosts/Schooner/darwin.nix

            # Home Manager configures the rcd user as part of the nix-darwin system.
            (mkHomeManager {
              system = "aarch64-darwin";
              confPath = "Schooner/rcd.nix";
            })
          ];
        };
      };

      checks = forAllSystems (
        system:
        nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          nixos-blahaj = self.nixosConfigurations.blahaj.config.system.build.toplevel;
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") {
          darwin-Schooner = self.darwinConfigurations.Schooner.config.system.build.toplevel;
        }
        // {
          pre-commit = preCommitBySystem.${system};
        }
      );
    };
}
