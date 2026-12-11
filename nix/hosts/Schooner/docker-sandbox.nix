{
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../../catppuccin.nix
    ../../direnv.nix
    ../../eza.nix
    ../../fish.nix
    ../../fzf.nix
    ../../git.nix
    ../../starship.nix
    ../../zoxide.nix
  ];

  home = {
    # Mirrors the generic utilities and language servers from hm_base.nix,
    # plus the tool profile this sandbox previously baked into the kit
    # image. This is the Home Manager configuration the sbx nix kit
    # builds and activates from github:AtomicMegaNerd/dotfiles
    # (homeConfigurations."agent@sandbox") when each sandbox is created.
    # OpenCode itself is never installed by Home Manager: it only ever
    # runs inside sbx via the built-in opencode workload, and its config
    # files are baked by the opencode-cfg kit.
    packages = with pkgs; [
      # Basic cli utilities
      curl
      wget
      dust
      duf
      zip
      unzip
      procs
      jq
      tree
      glow

      # Additional nix tooling
      nix-graph
      nix-tree

      # Common linters and LSP servers
      bash-language-server
      lua-language-server
      yaml-language-server
      yamllint
      nil
      nixfmt
      stylua
      tombi
      oxfmt
      markdownlint-cli2

      # The sandbox tool profile (previously the sbx kit's buildEnv)
      fish
      gh
      nushell
      just
      nixfmt-tree
    ];

    username = "agent";
    homeDirectory = "/home/agent";
    stateVersion = "24.11";
  };

  programs = {
    home-manager.enable = true;

    # Imports that don't need additional configuration
    bat.enable = true;
    delta = {
      enable = true;
      enableGitIntegration = true;
    };
    fd.enable = true;
    ripgrep.enable = true;

    # In the sandbox, git authenticates to GitHub through gh using the
    # proxy-managed GITHUB_TOKEN, not a credential manager.
    git.settings.credential = {
      helper = lib.mkForce "";
      "https://github.com".helper = "!gh auth git-credential";
    };
  };

  # We always want to use the XDG standards when possible.
  xdg = {
    enable = true;
    configFile."bat".source = ../../../static/common/bat;
  };
}
