# rcd-pi-cfg kit

Pi config layer for Docker Sandboxes, composed onto the `docker.io/sbx/pi`
workload. Deliberately unaware of nix: it only bakes plain files, so it
composes with any toolchain kit — nix today, mise or another image later.

| File                            | Purpose                                                        |
| ------------------------------- | -------------------------------------------------------------- |
| `rcd-pi-cfg.yaml`               | ssh agent, AGENTS.md profile, theme default, network access    |
| `rcd-pi-cfg.dockerfile`         | bakes `themes/`, sets `USER`                                   |
| `themes/catppuccin-frappe.json` | Catppuccin Frappe TUI theme, sapphire accent; default via hook |
| `sbx/static/AGENTS.md`                     | global guidance                                                |

The theme default is set by a `lifecycle@1` install hook that merges
`"theme": "catppuccin-frappe"` into `~/.pi/agent/settings.json` after the
base kit seeds it. The base kit rewrites that file from its args on every
(re)create, so selecting the theme once via `/settings` would not survive a
recreate — the hook re-applies it each time. The base image exposes no
`theme` kit argument (only `version`, `model`, `thinkingLevel`), which is why
the default lives here.
