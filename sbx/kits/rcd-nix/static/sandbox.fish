# AMN sandbox shell setup, baked by the rcd-nix kit.
# Tools here: fd, bat, and fish come from the docker-sandbox nix profile;
# rg, jq, tree, curl, wget, git, and gh ship with the workload image.

set -g fish_greeting

# Disable telemetry and other nonessential traffic
set -gx DISABLE_TELEMETRY 1
set -gx DISABLE_ERROR_REPORTING 1
set -gx DO_NOT_TRACK 1

# Extra CA bundle for Node.js tools behind the sandbox proxy
set -gx NODE_EXTRA_CA_CERTS /etc/ssl/certs/ca-certificates.crt

# Language tool install dirs (XDG defaults)
set -gx GOPATH $HOME/.local/share/go
set -gx CARGO_HOME $HOME/.local/share/cargo
fish_add_path -g $GOPATH/bin $CARGO_HOME/bin

alias cat "bat --paging=never --style=plain"

# Rex puts rex on the PATH of its own terminals; shells started outside
# Rex must re-add it (https://www.superlogical.com/rex/docs/automate/cli)
if set -q REX_BIN_DIR; and test -n "$REX_BIN_DIR"
    fish_add_path --path --prepend --move $REX_BIN_DIR
end
