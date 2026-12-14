{
  description = "AtomicMegaNerd's NixOS Flake";
  inputs = {
    # Note that we use nixpkgs (stable) for the core NixOS packages but nixpkgs-unstable
    # for everything else (home-manager and nix-darwin). This is intentional. The core OS
    # for my server can be more stable but I want all my development tools to be current.
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs-unstable.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
    pre-commit-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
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

      # We intentionally allow unfree packages on top of nixpkgs-unstable, which provides all of
      # our development tooling.
      unstablePkgs =
        system:
        import nixpkgs-unstable {
          inherit system;
          config.allowUnfree = true;
        };

      pkgsBySystem = forAllSystems unstablePkgs;

      buildHomeMgr =
        { system, confPath }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = pkgsBySystem.${system};
          modules = [
            ./nix/hosts/${confPath}
            ./nix/options.nix
            catppuccin.homeModules.catppuccin
            agenix.homeManagerModules.default
            {
              home.packages = [ agenix.packages.${system}.default ];
            }
            rex.homeManagerModules.default
          ];
        };

      # Git hooks shared by the devShell and the `pre-commit` flake check.
      mkPreCommit =
        system:
        pre-commit-hooks.lib.${system}.run {
          src = ./.;
          excludes = [
            "secrets/.*"
            ".*\\.age$"
            ".*\\.pem$"
            ".*\\.png$"
            ".*\\.tmTheme$"
          ];
          hooks = {
            deadnix.enable = true;
            hadolint.enable = true;
            markdownlint-cli2.enable = true;
            nixfmt.enable = true;
            oxfmt = {
              enable = true;
              # The oxfmt hook only targets JS/TS by default, but oxfmt itself
              # also formats markdown.
              types_or = nixpkgs.lib.mkForce [
                "javascript"
                "jsx"
                "ts"
                "tsx"
                "markdown"
              ];
            };
            statix.enable = true;
            stylua.enable = true;
            yamllint.enable = true;
            check-added-large-files.enable = true;
            check-case-conflicts.enable = true;
            check-executables-have-shebangs.enable = true;
            check-merge-conflicts.enable = true;
            check-symlinks.enable = true;
            detect-private-keys.enable = true;
            end-of-file-fixer.enable = true;
            mixed-line-endings.enable = true;
            trim-trailing-whitespace.enable = true;
          };
        };

      preCommitBySystem = forAllSystems mkPreCommit;

    in
    {
      # Runs only the hooks marked as formatters (nixfmt, oxfmt, stylua, …).
      formatter = forAllSystems (system: preCommitBySystem.${system}.formatter);

      # nvim plugin build tools (treesitter parsers, blink.cmp native fuzzy)
      devShells = forAllSystems (
        system:
        let
          pkgs = pkgsBySystem.${system};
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

            # Here we run a microVM on blahaj for the forejo CI/CD runner.
            microvm.nixosModules.host
            ./nix/hosts/blahaj/forgejo-runner.nix
            # We want our runner to use nixpkgs-unstable to ensure we get the latest version of
            # forgejo-runner from nixpkgs
            {
              microvm.vms.forgejo-runner.pkgs = nixpkgs-unstable.legacyPackages.x86_64-linux.extend microvm.overlays.default;
            }
          ];
        };
      };

      darwinConfigurations = {
        # M4 MacBook Air
        Schooner = nix-darwin.lib.darwinSystem {
          pkgs = pkgsBySystem.aarch64-darwin;
          modules = [
            ./nix/hosts/Schooner/darwin.nix
          ];
        };
      };

      homeConfigurations = {
        "rcd@blahaj" = buildHomeMgr {
          system = "x86_64-linux";
          confPath = "blahaj/rcd.nix";
        };
        "rcd@Schooner" = buildHomeMgr {
          system = "aarch64-darwin";
          confPath = "Schooner/rcd.nix";
        };
      };

      checks = forAllSystems (
        system:
        nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          nixos-blahaj = self.nixosConfigurations.blahaj.config.system.build.toplevel;
          home-rcd-blahaj = self.homeConfigurations."rcd@blahaj".activationPackage;
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") {
          darwin-Schooner = self.darwinConfigurations.Schooner.config.system.build.toplevel;
          home-rcd-Schooner = self.homeConfigurations."rcd@Schooner".activationPackage;
        }
        // {
          pre-commit = preCommitBySystem.${system};
        }
      );
    };
}
