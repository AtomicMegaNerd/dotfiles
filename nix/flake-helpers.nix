# Helpers shared by the flake's outputs. Each helper takes the flake inputs it
# needs and returns plain functions for building host configurations.
{
  nixpkgs,
  home-manager,
  catppuccin,
  agenix,
  rex,
  pre-commit-hooks,
}:
{
  # Home Manager runs as a module of each host's system manager (NixOS /
  # nix-darwin) instead of standalone. The wrapper imports the right Home
  # Manager module for the host's system, wires the common user modules in as
  # sharedModules, and each host points its rcd user config at the wrapper.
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
          ./options.nix
          catppuccin.homeModules.catppuccin
          agenix.homeManagerModules.default
          rex.homeManagerModules.default
          { home.packages = [ agenix.packages.${system}.default ]; }
        ];
        users.rcd.imports = [ ./hosts/${confPath} ];
      };
    };

  # Git hooks shared by the devShell and the `pre-commit` flake check.
  mkPreCommit =
    system:
    pre-commit-hooks.lib.${system}.run {
      src = ../.;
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
}
