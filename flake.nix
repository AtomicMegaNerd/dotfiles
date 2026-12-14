{
  description = "AtomicMegaNerd's NixOS Flake";
  inputs = {
    # Note that we use nixpkgs (stable) for the core NixOS packages but nixpkgs-unstable
    # for everything else (home-manager and nix-darwin). This is intentional. The core OS
    # for my server can be more stable but I want all my development tools to be current.
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs-unstable.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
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
      # x86_64-linux for blahaj and aarch64-darwin for Schooner. aarch64-linux
      # is for the Docker Sandbox agent on Apple Silicon: `nix develop -c <cmd>`
      # only works on this flake inside a sandbox when its arch has a devShell.
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      # We intentionally allow unfree packages on top of nixpkgs-unstable,
      # which provides all of our development tooling.
      unstablePkgs =
        system:
        import nixpkgs-unstable {
          inherit system;
          config.allowUnfree = true;
        };

      buildHomeMgr =
        { system, confPath }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = unstablePkgs system;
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

    in
    {
      formatter = forAllSystems (system: (unstablePkgs system).nixfmt-tree);

      # nvim plugin build tools (treesitter parsers, blink.cmp native fuzzy)
      devShells = forAllSystems (
        system:
        let
          pkgs = unstablePkgs system;
          toolchain = fenix.packages.${system}.stable.withComponents [
            "cargo"
            "rustc"
          ];
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              gcc
              tree-sitter
              nodejs-slim
              luajit
              yamllint
              hadolint
              markdownlint-cli2
              oxfmt
              stylua
              toolchain
            ];
          };
        }
      );

      nixosConfigurations = {
        blahaj = nixpkgs.lib.nixosSystem {
          modules = [
            ./nix/hosts/blahaj/configuration.nix
            agenix.nixosModules.default
            microvm.nixosModules.host
            ./nix/hosts/blahaj/forgejo-runner.nix
            # We again use a different package set for our microvm's that we run on our servers, which
            # also use nixpkgs-unstable
            {
              microvm.vms.forgejo-runner.pkgs = (nixpkgs-unstable.legacyPackages.x86_64-linux).extend microvm.overlays.default;
            }
          ];
        };
      };

      darwinConfigurations = {
        Schooner = nix-darwin.lib.darwinSystem {
          pkgs = unstablePkgs "aarch64-darwin";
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
        let
          pkgs = unstablePkgs system;
        in
        nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          nixos-blahaj = self.nixosConfigurations.blahaj.config.system.build.toplevel;
          home-rcd-blahaj = self.homeConfigurations."rcd@blahaj".activationPackage;
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") {
          darwin-Schooner = self.darwinConfigurations.Schooner.config.system.build.toplevel;
          home-rcd-Schooner = self.homeConfigurations."rcd@Schooner".activationPackage;
        }
        // {
          fmt =
            pkgs.runCommand "fmt-check"
              {
                nativeBuildInputs = [
                  self.formatter.${system}
                  pkgs.writableTmpDirAsHomeHook
                ];
              }
              ''
                treefmt --ci ${self}
                touch $out
              '';
        }
      );

    };
}
