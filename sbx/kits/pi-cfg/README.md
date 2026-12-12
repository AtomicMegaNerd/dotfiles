# pi-cfg kit

Pi config layer for Docker Sandboxes, composed onto the `docker.io/sbx/pi`
workload. Deliberately unaware of nix: it only bakes plain files, so it
composes with any toolchain kit — nix today, mise or another image later.

| File                            | Purpose                                                        |
| ------------------------------- | -------------------------------------------------------------- |
| `pi-cfg.yaml`                   | capabilities: ssh agent, AGENTS.md profile, network access     |
| `pi-cfg.dockerfile`             | bakes `settings.json` and `themes/`, sets `USER`              |
| `settings.json`                 | GLM-5.3 on OpenCode Go, catppuccin-frappe theme, project trust |
| `themes/catppuccin-frappe.json` | Catppuccin Frappe TUI theme, sapphire accent                   |
| `AGENTS.md`                     | global guidance                                                |
