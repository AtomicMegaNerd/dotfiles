# Beszel monitoring

[Beszel](https://beszel.dev) is a lightweight monitoring service. We are running Beszel as a podman container.

## Beszel Hub

The Hub is the core service which lives on `blahaj` at [beszel.nix](../../nix/hosts/blahaj/beszel.nix).

## Agent module

Agents are installed on all hosts except for macOS machines. For each NixOS host we use a container for the agent (see [beszel-agent.nix](../../nix/beszel-agent.nix)).

| Host        | Secret file                  |
| ----------- | ---------------------------- |
| `blahaj`    | `blahaj-beszel-agent.age`    |
| `blavingad` | `blavingad-beszel-agent.age` |

## Initial setup

Activate the Hub configuration in [beszel.nix](../../nix/hosts/blahaj/beszel.nix) first and apply it. Then open [monitor.megaparsec.ca](https://monitor.megaparsec.ca) and create the initial account.

## Adding an Agent

Add the agent for the host in the Beszel GUI. Store its `KEY` and `TOKEN` in `secrets/<host>-beszel-agent.age` according to the procedure in [secrets.md](../infra/secrets.md):

```text
KEY=<key-from-hub>
TOKEN=<token-from-hub>
```

Finally, declare `age.secrets.beszel-agent.file` in the host's config and import [beszel-agent.nix](../../nix/beszel-agent.nix). The agent's version must match the Hub's.

## Links

- [Services](./services.md) - Docs common to all services.
- [Podman](../infra/podman.md) - Podman network and DNS
- [Beszel Getting Started](https://beszel.dev/guide/getting-started)
- [Beszel Agent Installation](https://beszel.dev/guide/agent-installation)
- [Beszel Reverse Proxy](https://beszel.dev/guide/reverse-proxy)
- [Podman Monitoring](https://beszel.dev/guide/podman)
