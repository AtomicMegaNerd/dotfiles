# Blahaj

This is my primary home server: a ThinkCentre m910q running NixOS via `nixos-unstable`, with Home Manager integrated as a NixOS module. All of the homelab's stateful services run here.

| Item     | Value                                    |
| -------- | ---------------------------------------- |
| Hardware | ThinkCentre m910q (i5-6500T 8GB RAM)     |
| OS       | NixOS (`nixos-unstable`)                 |
| IPv4     | `192.168.1.232` (`enp0s31f6`)            |
| IPv6     | `2604:3d09:676:2d40:6e4b:90ff:fe4f:bed4` |

## Configuration

[configuration.nix](../../nix/hosts/blahaj/configuration.nix) is the Nix configuration.

## Links

- [Services](../services/services.md) - Everything running on `blahaj`
- [Podman](./podman.md) - Container network and DNS
- [DNS](./dns.md) - Internal DNS records
- [Backups](./backups.md) - Backup and restore
- [Secrets](./secrets.md) - Agenix and the blahaj host key
- [Systemd](./systemd.md) - systemd target reference from this machine
