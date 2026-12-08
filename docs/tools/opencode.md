# OpenCode configuration

On Schooner, OpenCode runs inside [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) —
isolated microVMs managed by the `sbx` CLI (Homebrew `docker/tap/sbx`, declared in
[nix-darwin](../../nix/hosts/Schooner/darwin.nix); the nixpkgs `docker-sbx` derivation fails to
build on macOS) — instead of on the host. Each sandbox has its own filesystem, Docker daemon, and
network, and mounts the
project directory read-write at the same absolute path, so agent edits appear in the real working
tree and get reviewed as an ordinary Git diff. Credentials are proxy-managed sentinels that never
enter the VM. The host-side Home Manager `programs.opencode` module and the `amn-agent` container
wrapper are gone; OpenCode's Home Manager configuration now targets the sandbox agent instead
([sandbox-agent.nix](../../nix/sandbox-agent.nix)).

The sandbox setup lives in [`static/hosts/Schooner/sbx`](../../static/hosts/Schooner/sbx/):

- [`opencode-config/`](../../static/hosts/Schooner/sbx/opencode-config/) — a v3 sandbox kit
  (mixin) layered on Docker's built-in `opencode` workload. It bakes the volatile
  `opencode.json` (the sandbox permission variant), installs a **single-user nix with a
  runtime-writable store**, and builds + activates the agent's **Home Manager configuration**
  from this flake (`homeConfigurations."agent@sandbox"`,
  [sandbox-agent.nix](../../nix/sandbox-agent.nix)) at sandbox creation — fish, the tool
  packages, the LSP servers, and the OpenCode `cli.json` and agents are managed by the same
  modules the hosts use. See the kit's `README.md` for ownership boundaries and nix caveats.
- [`sbxenv.yaml`](../../static/hosts/Schooner/sbx/sbxenv.yaml) — user defaults for
  `sbx env run`, deployed to `~/.sbxenv.yaml` by Home Manager
  ([rcd.nix](../../nix/hosts/Schooner/rcd.nix)).

## Sandbox permissions

The kit's `opencode.json` is deliberately looser than the strict host config that workmbp
symlinks to ([`static/common/opencode/opencode.json`](../../static/common/opencode/opencode.json)):

- `shell` is allowed outright: the microVM is the safety boundary. The workspace is the only
  writable host surface, egress is policy-gated, and credentials are proxy-managed.
- The secret-file read denies stay, and `edit` stays `ask`. Edits land in the real mounted
  working tree, so we keep human review of the tree itself. (With `shell` allowed, a shell
  `cat` can still read a denied file, so the read denies are a tooling guardrail, not a hard
  exfiltration boundary.)

## Project devShells

The sandbox has real nix: a single-user install with a runtime-writable store, baked into the
kit image. The agent enters project devShells explicitly per command — `nix develop -c go test
./...` — which works in OpenCode's non-interactive shells; interactively, direnv (with
nix-direnv) is hooked into fish so `cd` auto-loads the project's `.envrc`. The agent's own
environment comes from this flake: the kit's lifecycle hook builds
`homeConfigurations."agent@sandbox"` from `github:AtomicMegaNerd/dotfiles` and activates it at
sandbox creation, so env changes ship with a `git push` and a sandbox recreate (the sandbox sees
GitHub main, not your working tree). Caveats: nix builds use the unprivileged user-namespace
sandbox inside the sandbox (the microVM is the outer isolation boundary; substitutes cover our
devShells), and each sandbox's `/nix` state is its own, so each create re-fetches the flake's
inputs — a few minutes, one-time per sandbox.

## First run

```fish
nh darwin switch .         # installs the sbx CLI from Homebrew (docker/tap)
nh home switch .           # deploys ~/.sbxenv.yaml
sbx login                  # Docker OAuth, required
sbx policy init balanced   # egress preset: common dev services allowed, the rest ask
sbx skills import          # copy ~/.agents/skills into the shared sandbox skills store
```

Then from any project directory:

```fish
sbx env run                # builds the kit on first use, then attaches
```

Approve the environment plan on first use: it shows the kit, the sandbox-scoped `github` secret
(resolved from `gh auth token`), and the superlogical MCP registration. The built-in workload's
`github` credential covers both OpenCode's Copilot provider and the `gh` CLI via the
`GITHUB_TOKEN` sentinel. Remote MCP servers are brokered by the host-side gateway and merged
into the sandbox `opencode.json` at boot.

Kit changes (config, tools, pinned rev) require recreating the sandbox: `sbx env rm && sbx env
run`, or a new `--name`. Restarting an existing sandbox uses the kits it was created with.
Sandboxes persist across stops; `sbx rm` reclaims the disk.

Optional: opt out of CLI telemetry with `sbx settings set telemetry.disabled true` followed by
`sbx daemon restart`.

## Testing

[`tests/test-sbx-kit.sh`](../../tests/test-sbx-kit.sh) verifies the whole stack in layers:

- **Layer 0** (default, seconds): static checks — kit file set, permission variant, the inline
  `AGENTS.md` copy in the descriptor, descriptor and Dockerfile pins, flake wiring, module imports
  and static paths, and regression guards that the files Home Manager now owns stay out of the
  kit.
- **Layer 1** (`--nix`, minutes): builds `homeConfigurations."agent@sandbox".activationPackage`
  for real, cross-building aarch64-linux via the host's linux-builder.
- **Layer 2** (automatic when `sbx` is on PATH): `sbx env plan` against a generated throwaway
  project — validates descriptor parsing and kit resolution without creating anything.
- **Layer 3** (`--e2e`, minutes + GB): creates a throwaway sandbox and asserts inside it — HM
  tools on PATH, the baked `opencode.json` with the MCP gateway boot merge, the five agents,
  git-through-gh credentials, and `nix develop` on a generated mini flake.

Run `./tests/test-sbx-kit.sh` after any change to the kit, the flake, or `sandbox-agent.nix`;
add `--e2e` once `sbx` is installed and signed in. The script cleans up its throwaway sandbox
and temp files on the way out.

`sbx env` is experimental; if its format churns, the plain CLI still works:

```fish
sbx run opencode --kit ~/Code/Configs/dotfiles/static/hosts/Schooner/sbx/opencode-config
```

## workmbp

workmbp keeps its existing manual setup and is unchanged by this migration. OpenCode discovers
the agents from `~/.config/opencode/agents/`; the shared JSON does not define their inventory.
To use the shared settings, back up the existing global `opencode.json`, `opencode.jsonc`, and
`cli.json` if present, then create links to the dotfiles checkout. Do not leave the old
`opencode.jsonc` alongside the shared `opencode.json`: it can override the shared configuration.
If `~/.config/opencode` is itself a symlink, these operations affect its target.

```sh
DOTFILES="$HOME/path/to/dotfiles" # replace with the checkout's absolute path
ln -s "$DOTFILES/static/common/opencode/opencode.json" "$HOME/.config/opencode/opencode.json"
ln -s "$DOTFILES/static/common/opencode/cli.json" "$HOME/.config/opencode/cli.json"
```

If `XDG_CONFIG_HOME` is set, use `$XDG_CONFIG_HOME/opencode` instead of `~/.config/opencode`.
The shared configuration selects `fish`, which must be available on the machine. The TUI settings
dialog cannot write through these links; edit the shared `cli.json` in the checkout instead.
The experimental work container still copies the old work configuration files. If the global
config directory points into `workdotfiles/config/opencode`, changing those files to links
outside its build context can break the container build; the container has not been migrated.
