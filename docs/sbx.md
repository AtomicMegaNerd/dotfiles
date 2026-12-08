# Docker Sandboxes (sbx)

## Requirements

- Schooner — Apple silicon, macOS Sonoma or later
- this flake checked out, committed, and pushed to GitHub — sandbox creation fetches `github:AtomicMegaNerd/dotfiles#main`
- `gh` authenticated on the host

## One-time host setup

- `nh darwin switch .` — installs the `docker/tap/sbx` cask via Homebrew
- `nh home switch .` — deploys `~/.sbxenv.yaml`
- `sbx login`
- `sbx policy init balanced`
- `sbx skills import` — copies `~/.agents/skills` into the shared sandbox skills store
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

## Troubleshooting

- flake evaluation fails on an untracked file — `git add -N <file>` or commit; flakes only see tracked files
- `sbx env create --force` reports `global network policy has not been initialized` — run `sbx policy init balanced`
- aarch64-linux builds report `platform mismatch` or `failed to start SSH connection to 'linux-builder'` — run `sudo launchctl kickstart -k system/org.nixos.linux-builder`
- nixpkgs `docker-sbx` fails to build on macOS (`chflags: Operation not permitted`) — use the Homebrew cask instead
