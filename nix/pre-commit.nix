# Git hooks shared by the devShell and the `pre-commit` flake check.
{ lib, pre-commit-hooks }:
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
      types_or = lib.mkForce [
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
}
