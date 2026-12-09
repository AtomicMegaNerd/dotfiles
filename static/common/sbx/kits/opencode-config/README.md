# opencode-config kit

OpenCode layer for Docker Sandboxes, composed onto the built-in `opencode`
workload.

| File                         | Purpose                                                                  |
| ---------------------------- | ------------------------------------------------------------------------ |
| `opencode-config.yaml`       | capabilities: ssh agent, Home Manager lifecycle hooks, AGENTS.md profile |
| `opencode-config.dockerfile` | bakes `opencode.json` and `agents/`, sets `USER`                         |
| `opencode.json`              | permissions and model policy                                             |
| `AGENTS.md`                  | global guidance                                                          |
| `agents/`                    | agent definitions                                                        |
