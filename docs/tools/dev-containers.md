# Containerized developer tooling (superseded)

This plan — running OpenCode in Apple `container` images built from this flake
(`amn-opencode`, built by `amn-agent-build` and run by `amn-agent` from the former
`nix/dev-agents.nix`) — is superseded on Schooner by
[Docker Sandboxes](https://docs.docker.com/ai/sandboxes/).

What replaced each piece:

- The `amn-opencode` image → the built-in `sbx` `opencode` workload plus our
  [`opencode-config`](../../static/hosts/Schooner/sbx/opencode-config/) kit.
- The env-file secrets (`OPENCODE_API_KEY`, `GH_TOKEN`) → `sbx` proxy-managed credentials
  (`secrets.github.command: gh auth token` in `sbxenv.yaml`); real tokens never enter the VM.
- The container's user and write restrictions → microVM isolation with network, filesystem, and
  credential policy.
- `nix` inside the agent environment → the nix-built tool closure in the kit, pinned to the same
  nixpkgs revision as the host flake lock.

See [opencode.md](./opencode.md) for the current setup.
