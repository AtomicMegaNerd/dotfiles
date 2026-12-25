# LLM Agent Guidance

Please do not make modifications to this file except for basic typos and format fixes and only when asked to by the human.

## Main Reference Info

- Dotfiles as a Nix [flake](./flake.nix) for two hosts: `blahaj` (NixOS, `x86_64-linux`) and
  `Schooner` (macOS, `aarch64-darwin`).
- We use `nixos-unstable` as the single package source for all systems. Home Manager runs as a
  module of NixOS / nix-darwin rather than standalone. This is intentional.
- **Never** nag me about pinning versions. This is my homelab, I can live on the bleeding edge if I want to.

### Home Manager

Try to use home-manager modules and nix configuration whenever possible. Lots of examples in the `nix` directory in this repo.

- [Home Manager manual](https://nix-community.github.io/home-manager/)
- [Home Manager options](https://nix-community.github.io/home-manager/options.xhtml)
- [Our HM docs](./docs/reference/home-manager.md)

### Nix Darwin

- [nix-darwin manual](https://nix-darwin.github.io/nix-darwin/manual/)

We also install some Homebrew packages via nix-darwin. We prefer casks but formulas without dependencies are okay as a last resort. **NOTE** home-manager and darwin are separate. One does not update the other when `nh darwin switch .` is run.

### Nix Helper

Use [nh](https://github.com/nix-community/nh) whenever possible as it is faster and provides better output.

```bash
nh os switch . # NixOS only
nh darwin switch . # Mac only
nh search package $PACKAGE
nh search options $OPTION
```

Home Manager is applied as part of `nh os switch` / `nh darwin switch`; there is no separate
`nh home switch`.

### Agenix

[agenix](https://github.com/ryantm/agenix) encrypts secrets so they can be stored in the flake. See [secrets.md](./docs/infra/secrets.md).

## Repo Structure

- `flake.nix`
- `docs/` - Documentation
- `nix/` - Nix code for shared and host modules
- `sbx/` - Docker Sandbox infrastructure for running LLM Agents
- `static/` - Static files like keys and static configs
- `secrets/` - agenix files

## Notes

### Podman

Services run as Podman containers on blahaj on Podman's default dual-stack network and reach each other by container name. Caddy reverse proxy handles TLS termination for internal hostnames.

- [Podman](./docs/infra/podman.md) - Container setup using `podman`.
- [Internal TLS](./docs/infra/tls-internal.md) - Certificate generation and Caddy configuration

### OpenCode

On Schooner, OpenCode runs inside [Docker Sandboxes for Coding Agents](https://www.docker.com/products/docker-sandboxes/).

- The sandbox configuration lives in [opencode.sbxenv.yaml](./sbx/envs/opencode.sbxenv.yaml)
- The kits are found in [sbx/kits](./sbx/kits/)
- See [docs/tools/sbx.md](./docs/tools/sbx.md) and [docs/tools/opencode.md](./docs/tools/opencode.md).
- [OpenCode docs](https://opencode.ai/docs/).

### Pi

On Schooner, Pi runs in its own Docker Sandbox

- The sandbox configuration is in [pi.sbxenv.yaml](./sbx/envs/pi.sbxenv.yaml).
- The kits are found in [sbx/kits](./sbx/kits/)
- See [docs/tools/sbx.md](./docs/tools/sbx.md) and [docs/tools/pi-agent.md](./docs/tools/pi-agent.md).
- [Pi docs](https://pi.dev/)

### Rift

[Rift docs](https://acsandmann.github.io/rift-docs/). A tiling window manager for macOS. See [rift.nix](./nix/rift.nix).

### Catppuccin Theming

[catppuccin/nix docs](https://github.com/catppuccin/nix/tree/main/docs). Flavor and accent are set once in `nix/options.nix` as `amnOptions.catppuccin.*`. It also exposes a `palette` attrset for programs without a Catppuccin module. Neovim is excluded because it manages its own theme. See [options.nix](./nix/options.nix) and [catppuccin.nix](./nix/catppuccin.nix).

### Neovim

[Neovim docs](https://neovim.io/doc/). The Neovim config lives in [`static/common/nvim`](./static/common/nvim/) and Home Manager creates a mutable symlink to it at `~/.config/nvim`. See [neovim.nix](./nix/neovim.nix) and [docs/tools/neovim.md](./docs/tools/neovim.md).

### Shells

[Fish docs](https://fishshell.com/docs/current/) and [Nushell book](https://www.nushell.sh/book/). Fish is the primary shell, but Nushell is also configured. They duplicate their environment variables and PATH setup, so keep [fish.nix](./nix/fish.nix) and [nushell.nix](./nix/nushell.nix) in sync.

### Agent Skills

Skills are listed in `nix/agent-skills.nix` and installed to `~/.agents/skills/` by the [skills](https://skills.sh/docs) CLI during Home Manager activation. `sbx skills import` copies them into the shared store that sandboxed agents read.

### Rex

[Rex docs](https://www.superlogical.com/rex/docs/). A terminal multiplexer for coding agents with a Lua API; installed from the `rex` flake input. [rex.nix](./nix/rex.nix) deploys Schooner's `init.lua` and the shared [`amn_rex_lib.lua`](./static/common/rex/amn_rex_lib.lua) library; blahaj runs it as a service (`services.rex.enable`). See [docs/tools/rex.md](./docs/tools/rex.md).

### Beszel

The Beszel Hub runs on blahaj. We have agents on blahaj and on its vm's. Caddy serves the Hub at `monitor.megaparsec.ca`. Beszel can notify about service failures while blahaj is running, but cannot notify if the host is offline.

- [Beszel](./docs/services/beszel.md) - Hub, Agent, and alert setup
- [Services](./docs/services/services.md) - Caddy routes

## Lua Testing Notes

> [!IMPORTANT] In this project we use the easy to understand term **Mock** to represent a fake version of an object or a function that returns fake test data. Other terms like **Spy** or **Stub** are sometimes used, but not in this project.

### Principles

- Pass in services to functions as arguments (dependency injection to make them easy to mock).
- Replace globals that cannot be injected with mocks.
- Keep tests as simple as possible. Do not overengineer.
- Never write functions that are included by the libraries we are using.

### LuaUnit Setup

- LuaUnit vendored single-file at `static/common/rex/vendor/luaunit.lua`
- Tests beside the library (`static/common/rex/amn_rex_lib_test.lua`); `rex do` puts the script's own directory on `package.path`, so `require("amn_rex_lib")` and `require("vendor.luaunit")` resolve without path plumbing.
- Runner: `os.exit(lu.LuaUnit.run())` — verified to set the exit code under `rex do`.

### Rex runtime quirks vs stock Lua 5.1

- `os.date` rejects `nil`
- `rex.exec` argv never expands `~`;
- `rex do` scripts get no default `session_id`.

## More Information

- [README.md](./README.md)
- [Internal TLS](./docs/infra/tls-internal.md)
- [DNS](./docs/infra/dns.md)
- [Secrets](./docs/infra/secrets.md)
