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
    fenix.url = "github:nix-community/fenix";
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

      # This is for building NixOS configurations, where we are running the full NixOS Linux
      # distribution
      vmPkgs = (nixpkgs-unstable.legacyPackages.x86_64-linux).extend microvm.overlays.default;

      # We can define a set of VM's for each host
      vmHostModules = {
        blahaj = [
          microvm.nixosModules.host
          ./nix/hosts/blahaj/forgejo-runner.nix
          {
            microvm.vms.forgejo-runner.pkgs = vmPkgs;
          }
        ];
      };

      buildNixOS =
        hostname:
        nixpkgs.lib.nixosSystem {
          modules = [
            ./nix/hosts/${hostname}/configuration.nix
            agenix.nixosModules.default
          ]
          ++ (vmHostModules.${hostname} or [ ]);
        };

      # This is for building Home Manager configurations which are used on all of our Nix systems
      # agenix, catppuccin, and rex are optional modules so are booleans here.
      buildHomeMgr =
        {
          system,
          confPath,
          withAgenix ? true,
          withCatppuccin ? true,
          withRex ? true,
        }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = unstablePkgs system;
          modules = [
            ./nix/hosts/${confPath}
          ]
          ++ (nixpkgs.lib.optionals withCatppuccin [
            ./nix/options.nix
            catppuccin.homeModules.catppuccin
          ])
          ++ (nixpkgs.lib.optionals withAgenix [
            agenix.homeManagerModules.default
            { home.packages = [ agenix.packages.${system}.default ]; }
          ])
          ++ (nixpkgs.lib.optionals withRex [ rex.homeManagerModules.default ]);
        };

      # This is for building nix-darwin configurations, which are used to manage macOS systems
      buildDarwinConf =
        hostname:
        nix-darwin.lib.darwinSystem {
          pkgs = unstablePkgs "aarch64-darwin";
          modules = [
            ./nix/hosts/${hostname}/darwin.nix
          ];
        };

    in
    {
      formatter = forAllSystems (system: (unstablePkgs system).nixfmt-tree);

      packages = forAllSystems (system: {
        sandbox-home =
          (buildHomeMgr {
            system = system;
            confPath = "Schooner/docker-sandbox.nix";
            withAgenix = false;
            withRex = false;
          }).activationPackage;
      });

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
              toolchain
            ];
          };
        }
      );

      nixosConfigurations = {
        blahaj = buildNixOS "blahaj";
      };

      darwinConfigurations = {
        Schooner = buildDarwinConf "Schooner";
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
        "agent@sandbox" = buildHomeMgr {
          system = "aarch64-linux";
          confPath = "Schooner/docker-sandbox.nix";
          withAgenix = false;
          withRex = false;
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
      );

    };
}
