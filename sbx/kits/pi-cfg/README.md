# pi-cfg kit

Pi config layer for Docker Sandboxes, composed onto the `docker.io/sbx/pi`
workload. Deliberately unaware of nix: it only bakes plain files, so it
composes with any toolchain kit — nix today, mise or another image later.

| File                            | Purpose                                                        |
| ------------------------------- | -------------------------------------------------------------- |
| `pi-cfg.yaml`                   | ssh agent, AGENTS.md profile, network access                   |
| `pi-cfg.dockerfile`             | bakes `themes/`, sets `USER`                                  |
| `themes/catppuccin-frappe.json` | Catppuccin Frappe TUI theme, sapphire accent                   |
| `AGENTS.md`                     | global guidance                                                |
