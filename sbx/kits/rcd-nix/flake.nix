{
  description = "rcd-nix flake for Docker Sandbox for Agents (sbx)";
  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

  outputs =
    { nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      # The kit's lifecycle installs this into the agent's nix profile.
      # Only utilities the built-in opencode workload image does not
      # already ship: it provides rg, jq, tree, curl, wget, git, gh.
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          docker-sandbox = pkgs.buildEnv {
            name = "docker-sandbox";
            paths = with pkgs; [
              fd
              bat
              fish
              skills
              nh
              neovim
              nixfmt
              statix
              deadnix
              nurl
              python3
              oxfmt
              markdownlint-cli2
              lua-language-server
              yamllint
              hadolint
              tombi
              stylua
              nushell
            ];
          };
        }
      );
    };
}
