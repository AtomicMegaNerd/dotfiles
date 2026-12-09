# opencode-config kit

A v3 sandbox kit (mixin) for Docker Sandboxes, layered on Docker's built-in `opencode` workload:

```fish
sbx run opencode --kit ~/Code/Configs/dotfiles/static/hosts/Schooner/sbx/opencode-config
```

The `~/.sbxenv.yaml` deployed by Home Manager selects this kit automatically for `sbx env run`
from any project directory. See [docs/tools/opencode.md](../../../../docs/tools/opencode.md).

## What it adds

- `opencode.json` — the sandbox variant of our permissions: `shell` allowed outright (the microVM
  is the safety boundary: the workspace is the only writable host surface, egress is
  policy-gated, credentials are proxy-managed sentinels that never enter the VM), secret-file
  read denies kept, and `edit` stays `ask` because edits land in the real mounted working tree.
  This file is baked root-owned and is the repo's only OpenCode permissions config; the sandbox
  MCP gateway boot merge rewrites it through the agent-owned directory at every start.
- **OpenCode Go as the only model source.** The baked config also pins the default model to
  `opencode-go/glm-5.3` and denies every provider except `opencode-go` via `provider.use`
  policies, so `/models` lists only OpenCode Go models. Copilot and the separate `opencode`
  Console provider stay hidden even though their credentials are present (`gh` uses
  `GITHUB_TOKEN` directly and is unaffected). The baked file is the sandbox's global config and
  global policies outrank project-level ones, so a checkout cannot re-enable a denied provider.
- **Single-user nix, baked at build, writable at runtime.** Installed by the
  [NixOS nix-installer](https://github.com/NixOS/nix-installer) (the NG installer forked from
  Determinate Systems), pinned to release `2.35.4` and verified against the release `SHA256SUMS`.
  The installer has no unprivileged Linux mode (`--init none` is root-only), so it runs as root in
  the build stage and the finished store is handed wholesale to UID 1000 (`agent`) with
  `build-users-group` emptied. There is no daemon and no build users; build isolation comes from
  nix's unprivileged user-namespace sandbox — `sandbox = false` is not viable, because unsandboxed
  builds abort on the first tool that creates the hardcoded `/homeless-shelter` HOME, which the
  fish-completion derivations do. The microVM remains the outer isolation boundary, and our
  devShells realize almost entirely from `cache.nixos.org` substitutes anyway. Bumping the
  installer is editing `NIX_INSTALLER_VERSION` in the Dockerfile.
- **The agent's Home Manager configuration, built from the main flake.** A lifecycle hook builds
  `homeConfigurations."agent@sandbox"` (or `agent@sandbox-x86_64`, by `uname -m`) from
  `github:AtomicMegaNerd/dotfiles` and activates it at sandbox creation: fish, direnv, fzf,
  starship, zoxide, eza, bat, git/delta, the tool packages, the hm_base LSP servers, and the
  OpenCode `cli.json` + agents land in the agent's home via
  [nix/sandbox-agent.nix](../../../../../nix/sandbox-agent.nix) and the same modules the hosts
  use. The flake ref floats with main; the flake's own lock pins every input. Agent env changes
  ship with a `git push` and a sandbox recreate — no kit rebuild.
- The composed `AGENTS.md` content, inlined in the descriptor's `agent-context` capability:
  the workload's stub plus a verbatim copy of `static/hosts/Schooner/opencode/AGENTS.md` with a
  kit-added "Sandbox notes" section. Inline because `agent-context@2` has no `contentFile` field.
- **The user's SSH agent, bounded.** An optional `ssh-agent@1` capability asks for the host agent
  (1Password on Schooner) so the agent can sign commits and reach GitHub over SSH; private keys stay
  on the host. It admits only git's commit/tag signatures and `git` logins to GitHub, and only
  forwards when the host points `ssh.agentSocketPath` at the agent. See
  [docs/sbx.md](../../../../../docs/sbx.md).

The built-in workload supplies the agent itself, the provider credentials (the `github` secret
covers both OpenCode's Copilot provider and `gh` via the `GITHUB_TOKEN` sentinel), the shared
skills mount, and the MCP gateway seed that gets merged into the baked `opencode.json` at boot.

## Ownership boundaries

| Path in the sandbox | Owner |
| --- | --- |
| `~/.config/opencode/opencode.json` | this kit (baked; volatile — the gateway boot merge rewrites it) |
| `~/.config/opencode/AGENTS.md` | composed at runtime by the workload's agent-context from the inline content in `opencode-config.yaml` |
| `~/.config/opencode/cli.json`, `~/.config/opencode/agents/` | Home Manager (`programs.opencode` in `nix/sandbox-agent.nix`) |
| fish, starship, tools, LSP servers, `~/.nix-profile` | Home Manager (`nix/sandbox-agent.nix`) |
| `/nix` | baked single-user store (NixOS nix-installer) |

## Project devShells

The sandbox consumes project flakes directly (starfeed et al.): the agent enters them explicitly
with `nix develop -c <cmd>`. The dotfiles flake lists `aarch64-linux` in `systems`, so its own
devShell (the nvim plugin build tools) works in a sandbox too. Egress for the nix channel/release/cache tarballs,
`pkgs.superlogical.com` (the rex flake input), and the Go module proxy is declared in
`opencode-config.yaml`. Each sandbox's `/nix` state is its own (only the base install is shared
via the image), so each create re-fetches the flake inputs and re-realizes Home Manager from
binary-cache substitutes — a few minutes, one-time per sandbox.

## Copies and sync rules

The `agent-context` content in `opencode-config.yaml` is a **copy** of
`static/hosts/Schooner/opencode/AGENTS.md` with a kit-added "Sandbox notes" section after the
verbatim part. When the source changes, re-copy it into the descriptor's `content:` block (inline
is required: `agent-context@2` has no `contentFile` field), review the notes section, and
recreate sandboxes (`sbx env rm && sbx env run`, or a new `--name`): restarting an existing
sandbox keeps the kits it was created with.

Everything else (cli.json, agents, fish, packages) is managed by the flake directly and needs no
copying — edit `nix/sandbox-agent.nix` or the `static/` sources it reads.
