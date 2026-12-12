{
  lib,
  pkgs,
  ...
}:
let
  isMac = pkgs.stdenv.hostPlatform.isDarwin;
in
{
  programs.fish = {
    enable = true;
    shellInit = ''
      set -g fish_greeting
      set -gx GOPATH $XDG_DATA_HOME/go
      set -gx CARGO_HOME $XDG_DATA_HOME/cargo

      # Disable telemetry and other nonessential traffic
      set -gx DISABLE_TELEMETRY 1
      set -gx DISABLE_ERROR_REPORTING 1
      set -gx DO_NOT_TRACK 1

      # On some systems eza may not use $XDG_CONFIG_HOME by default
      set -gx EZA_CONFIG_DIR $XDG_CONFIG_HOME/eza

      # Set man pager to neovim
      set -gx MANPAGER "nvim +Man!"

      # Extra CA bundle for Node.js tools
      set -gx NODE_EXTRA_CA_CERTS /etc/ssl/certs/ca-certificates.crt

      fish_add_path -g $GOPATH/bin
      fish_add_path -g $HOME/.local/bin
      fish_add_path -g $CARGO_HOME/bin
    ''
    + lib.optionalString isMac ''
      fish_add_path -g /opt/homebrew/bin
      fish_add_path -g /Applications/Bear.app/Contents/MacOS
    ''
    + ''
      # Rex puts rex on the PATH of its own terminals; shells started outside
      # Rex must re-add it (https://www.superlogical.com/rex/docs/automate/cli)
      if set -q REX_BIN_DIR; and test -n "$REX_BIN_DIR"
          fish_add_path --path --prepend --move $REX_BIN_DIR
      end
    '';

    shellAliases = {
      ls = "eza";
      ll = "eza -lah";
      df = "duf";
      cat = "bat --paging=never --style=plain";
      grep = "rg";
      vim = "nvim";
      lg = "lazygit";
    };

    # Schooner only, sbx is installed there (see darwin.nix and docs/tools/sbx.md)
    functions = lib.optionalAttrs isMac {
      sbxagent = {
        description = "Create or remove a Docker Sandbox for an agent in the current project";
        body = ''
          if test (count $argv) -ne 2
              echo "usage: sbxagent create|rm <agent>" >&2
              return 1
          end

          set -l cmd $argv[1]
          set -l agent $argv[2]

          switch $cmd
              case create rm
              case '*'
                  echo "sbxagent: unknown command '$cmd' (expected create or rm)" >&2
                  return 1
          end

          # Set by programs.nh.flake in hm_base.nix: NH_FLAKE on nh >= 4, FLAKE on older
          set -l flake_dir
          if set -q NH_FLAKE
              set flake_dir $NH_FLAKE
          else if set -q FLAKE
              set flake_dir $FLAKE
          else
              echo "sbxagent: NH_FLAKE/FLAKE is not set" >&2
              return 1
          end

          set -l env_file $flake_dir/sbx/envs/$agent.sbxenv.yaml
          if not test -f $env_file
              echo "sbxagent: no env file for agent '$agent': $env_file" >&2
              return 1
          end

          sbx env $cmd --name (basename $PWD)-$agent --env-arg "workspace=$PWD" $env_file
        '';
      };
    };
  };
}
