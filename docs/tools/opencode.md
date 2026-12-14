# OpenCode

[OpenCode](https://opencode.ai) is an open-source coding agent with a terminal UI. For my setup, OpenCode always runs inside [Docker sandboxes](./sbx.md). OpenCode is a **batteries included** agentic harnesses with a lot of different features and capabilities built in. It has a separate client TUI and background service and many different options available out of the box.

See [AGENTS.md](../../sbx/kits/rcd-agent-context/AGENTS.md) for user instructions for all OpenCode sessions.

## Sandbox

The OpenCode sandbox is defined by [opencode.sbxenv.yaml](../../sbx/envs/opencode.sbxenv.yaml) and the various kits that are added in the [kits](../../sbx/kits/) directory.

## Model Providers

I have an [OpenCode-Go](https://opencode.ai/console/go) subscription.

### Permissions

- Shell access and file edits are allowed; web search is disabled because it requires use of a third party service.
- Reading secret files (`.env`, SSH keys, credentials) is denied.

## Custom Agents

Defined in [agents/](../../sbx/kits/rcd-opencode-cfg/agents/). Each agent gates the skills that
`sbx skills import` mounts into the sandbox.

| Agent          | Purpose                                        |
| -------------- | ---------------------------------------------- |
| `rcd-go`       | Go programming, build, lint, and test          |
| `rcd-lua`      | Lua 5.1 for Neovim and Rex configs             |
| `rcd-nix`      | Nix, Home Manager, nix-darwin, and NixOS       |
| `python-coder` | Python packaging, linting, typing, and testing |
| `react-coder`  | React front-end development                    |

## Links

- [OpenCode docs](https://opencode.ai/docs/)
- [Providers](https://opencode.ai/docs/providers/)
