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
    disko = {
      url = "github:nix-community/disko";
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
      nixpkgs,
      pre-commit-hooks,
      home-manager,
      nix-darwin,
      agenix,
      disko,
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

      helpers = import ./nix/flake-helpers.nix {
        inherit
          nixpkgs
          home-manager
          catppuccin
          agenix
          rex
          pre-commit-hooks
          ;
      };
      inherit (helpers) mkHomeManager mkPreCommit;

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
            # This bit of shenanigans disables installing the pre-commit hooks in Docker sandboxes
            # as we use direct mode for mounting our projects. The host and sandbox would conflict
            # over the nix path to the pre-commit bits in the devShell. Docker sandboxes all set
            # a `SANDBOX_NAME` environment variable so we can filter based on that.
            shellHook =
              let
                preCommitCfg = preCommit.config;
              in
              ''
                export PATH=${preCommitCfg.package}/bin:$PATH
                if [ -z "''${SANDBOX_NAME:-}" ]; then
                  ${preCommitCfg.installationScript}
                fi
              '';
          };
        }
      );

      nixosConfigurations = {
        # m910q i5 8500T Home Server
        blavingad = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [
            ./nix/hosts/blavingad/configuration.nix
            agenix.nixosModules.default
            disko.nixosModules.default

            # Home Manager configures the rcd user as part of the NixOS system.
            (mkHomeManager {
              system = "x86_64-linux";
              confPath = "blavingad/rcd.nix";
            })
          ];
        };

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
    };
}
