# Docker Sandboxes (sbx)

## Requirements

- `gh` authenticated on the host

## One-time host setup

- `nh darwin switch .` — installs the `docker/tap/sbx` cask via Homebrew
- `nh home switch .` — deploys `~/.sbxenv.yaml`
- `sbx login`
- `sbx policy init balanced`
- `sbx skills import` — copies `~/.agents/skills` into the shared sandbox skills store
- `printf '%s' "$OPENCODE_API_KEY" | sbx secret set-custom --host opencode.ai --env OPENCODE_API_KEY --value-stdin` — the OpenCode Go API key from the console; proxy-managed, egress to `opencode.ai` is already allowed
- `sbx settings set ssh.agentSocketPath "$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock" && sbx daemon restart` — forwards the 1Password SSH agent into sandboxes for commit signing and Git over SSH; the kit asks for it (bounded), and the default `SSH_AUTH_SOCK` on macOS is Apple's agent, not 1Password
- `sudo launchctl kickstart -k system/org.nixos.linux-builder` — only when the aarch64-linux builder VM is down
- `sbx settings set telemetry.disabled true && sbx daemon restart` — optional

## Repo layout

- `static/hosts/Schooner/sbx/opencode-config/` — the sandbox kit (baked `opencode.json`, descriptor with inline `AGENTS.md` guidance, Dockerfile)
- `static/hosts/Schooner/sbx/sbxenv.yaml` — source for `~/.sbxenv.yaml`
- `nix/sandbox-agent.nix` — the agent Home Manager module, built by `homeConfigurations."agent@sandbox"` in `flake.nix`
- `nix/hosts/Schooner/darwin.nix` — the `docker/tap` tap and the `docker/tap/sbx` cask
- `tests/test-sbx-kit.sh` — test harness

## Verify

- `./tests/test-sbx-kit.sh` — static checks plus `sbx env plan`
- `./tests/test-sbx-kit.sh --nix` — builds `homeConfigurations."agent@sandbox".activationPackage`
- `./tests/test-sbx-kit.sh --e2e` — creates, asserts, and removes a throwaway sandbox

## Daily use

- `sbx env run` from a project directory
- `nix develop -c <cmd>` for project devShells inside the sandbox
- agent environment change: edit `nix/sandbox-agent.nix`, commit, push, then `sbx env rm && sbx env run`
- kit change: edit the kit, commit, then `sbx env rm && sbx env run`
- the `agent-context` content in `opencode-config.yaml` is a copy of `static/hosts/Schooner/opencode/AGENTS.md` — re-copy it when the source changes
- nix installer bump: `NIX_INSTALLER_VERSION` in `opencode-config.dockerfile`

## Models

The baked `opencode.json` defaults the agent to `opencode-go/glm-5.3` and denies every provider
except `opencode-go` (`provider.use` policies), so `/models` lists only OpenCode Go models;
Copilot and the `opencode` Console provider stay hidden even though their credentials exist.
Changing the model or the policy is a kit change: edit the kit, commit, then
`sbx env rm && sbx env run`.

## Troubleshooting

- flake evaluation fails on an untracked file — `git add -N <file>` or commit; flakes only see tracked files
- `sbx env create --force` reports `global network policy has not been initialized` — run `sbx policy init balanced`
- aarch64-linux builds report `platform mismatch` or `failed to start SSH connection to 'linux-builder'` — run `sudo launchctl kickstart -k system/org.nixos.linux-builder`
- nixpkgs `docker-sbx` fails to build on macOS (`chflags: Operation not permitted`) — use the Homebrew cask instead
- the sandbox agent has no skills — check `sbx skills ls`; if it is empty run `sbx skills import`, then restart the sandbox and start a new agent session (a read-only sandbox links new store entries when it starts, and agents may only scan for skills at startup)
- `SSH_AUTH_SOCK` is unset in the sandbox — the kit's `ssh-agent@1` entry is optional, so the host forwarded no agent: check `sbx settings get ssh.agentSocketPath` and `sbx settings get ssh.agentForwardingEnabled`, fix with the setup command above, then `sbx daemon restart`
- `ssh -T git@github.com` is closed immediately — SSH is non-HTTP traffic and needs its own rule even for an allowed domain: `sbx policy allow network --sandbox <name> github.com:22`
