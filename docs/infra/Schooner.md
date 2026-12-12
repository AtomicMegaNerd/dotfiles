# Schooner

My Mac laptop for writing code and playing [Factorio](https://www.factorio.com/).

| Item     | Value                                    |
| -------- | ---------------------------------------- |
| Hardware | MacBook Air (M4 32GB of unified memory)  |
| OS       | macOS via nix-darwin, `nixpkgs-unstable` |
| IPv4     | `192.168.1.238`                          |
| IPv6     | `2604:3d09:676:2d40:85b:b73e:966d:2c53`  |

## Configuration

- [darwin.nix](../../nix/hosts/Schooner/darwin.nix) is the nix-darwin configuration.
- [rcd.nix](../../nix/hosts/Schooner/rcd.nix) is my Home Manager user.

## Links

- [Docker Sandboxes](../tools/sbx.md) - OpenCode agents run on this machine
- [Rex](../tools/rex.md) - Deploys Schooner's Rex configuration
- [Internal TLS](./tls-internal.md) - macOS trust store configuration
- [Secrets](./secrets.md) - Creating agenix secrets from Schooner
- [DNS](./dns.md) - Internal DNS records
