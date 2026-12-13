# rcd-opencode-cfg kit

OpenCode config layer for Docker Sandboxes, composed onto the built-in
`opencode` workload. Deliberately unaware of nix: it only bakes plain
files, so it composes with any toolchain kit — nix today, mise or
another image later.

| File                          | Purpose                                                        |
| ----------------------------- | -------------------------------------------------------------- |
| `rcd-opencode-cfg.yaml`       | capabilities: ssh agent, AGENTS.md profile                     |
| `rcd-opencode-cfg.dockerfile` | bakes `opencode.json`, `cli.json`, and `agents/`, sets `USER`  |
| `opencode.json`               | permissions and model policy                                   |
| `cli.json`                    | TUI preferences: catppuccin theme, attention notifications     |
| `sbx/static/AGENTS.md`                   | global guidance (shared with rcd-pi-cfg)                                                |
| `agents/`                     | agent definitions                                              |

The tool profile and the Home Manager activation live in the `rcd-nix` kit,
not here.
