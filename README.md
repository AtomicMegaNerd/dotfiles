# AtomicMegaNerd's NixOS Flake and Related Configs

![AtomicMegaNerd](./static/images/RCD-AtomicMegaNerd-Beard-400.png)

---

## Introduction

This is personal Nix flake for my hardware. I have gradually been improving this flake over time as I learn more and more about Nix. This flake is pretty comprehensive at this point and manages the large majority of my system configuration from a shell/TUI perspective.

### Core Nix Components

Besides NixOS itself, we use the following in this flake:

- [home-manager](https://github.com/nix-community/home-manager) manages dotfiles for users,
  running as a module of NixOS / nix-darwin on all systems.
- [nix-darwin](https://github.com/nix-darwin/nix-darwin) is Nix for macOS.

### Systems Managed By This Flake

| Host      | OS    | Platform       | Nix Channel    | Notes              |
| --------- | ----- | -------------- | -------------- | ------------------ |
| blahaj    | NixOS | x86_64-linux   | nixos-unstable | ThinkCentre Server |
| blavingad | NixOS | x86_64-linux   | nixos-unstable | ThinkCentre Server |
| Schooner  | macOS | aarch64-darwin | nixos-unstable | MacBook Air        |

---

## Setup

Nix has to be installed on the system. Of course on NixOS systems `nix` is pre-installed. On non-Nix machines use [nix-installer](https://github.com/NixOS/nix-installer).

For all systems we start by cloning this repo and then we `cd` into it:

```bash
mkdir -p ~/Code/Configs
cd ~/Code/Configs
git clone https://github.com/AtomicMegaNerd/dotfiles
cd dotfiles
```

> [!NOTE]
> For external users you need to update the flake to match your infrastructure.

### MacOS

We need to bootstrap nix-darwin first. This will enable flake support as well.

```bash
sudo nix --extra-experimental-features "nix-command flakes" \
  run nix-darwin -- switch --flake .#Schooner
```

If this doesn't work, enable experimental features in the config:

```bash
echo "experimental-features = nix-command flakes" | sudo tee -a /etc/nix/nix.conf
sudo launchctl stop org.nixos.nix-daemon
sudo launchctl start org.nixos.nix-daemon
sudo mv /etc/nix/nix.conf /etc/nix/.before-darwin
```

Then try the nix command again.

> [!IMPORTANT]
> The last step is needed so nix-darwin can replace nix.conf with its own configuration.

### NixOS

```bash
sudo nix --extra-experimental-features "nix-command flakes" \
  run nixos-rebuild -- switch --flake .#blahaj
```

Home Manager runs as a module of NixOS / nix-darwin, so the bootstrap commands above deploy
the user configuration as well. There is no separate Home Manager bootstrap or switch.

---

## Operation

Once the initial bootstrap is done you may need to start a new terminal shell or even logout and log back into the system to fully load your new shell config including the updates to the PATH.

### Nix Commands

Nix Helper is a replacement for some nix CLI commands that is better engineered and easier to use [nh](https://github.com/nix-community/nh)

> [!NOTE]
> If you add the `NH_FLAKE` environment variable and point it to your flake, you don't have to provide a path to the commands below.
>
> ```fish
> set -gx NH_FLAKE $HOME/Code/Configs/dotfiles
> ```

Use the following commands to apply configuration:

#### NixOS

```fish
nh os switch
```

#### Nix-Darwin

```fish
nh darwin switch
```

Home Manager is applied as part of the system rebuild above on all systems.

---

## Neovim

The shared Neovim configuration lives in [`static/common/nvim`](./static/common/nvim/). Home
Manager links it to `~/.config/nvim`.

---

## Docker Sandbox

I use [Docker Sandbox](./docs/tools/sbx.md) also called `sbx` to run all of my LLM agentic harnesses safely in a sandbox. This technology is amazing. The two harnesses I run:

| Harness  | Docs                                    |
| -------- | --------------------------------------- |
| OpenCode | [opencode.md](./docs/tools/opencode.md) |
| Pi       | [pi-agent.md](./docs/tools/pi-agent.md) |

---

## Repository Structure

This is the structure of this repo:

- `flake.nix` - The Nix flake file that defines the NixOS and nix-darwin configurations, with
  Home Manager integrated into each host.
- `docs/` - Documentation
- `nix/` - Nix code for shared and host modules.
- `sbx/` - Docker Sandbox infrastructure for running LLM Agents.
- `static/` - Directory containing static files used in configurations.
- `secrets/` - Managing secrets with agenix and op (1Password CLI).

---

## Next Steps

Below are some ideas I want to explore for my homelab.

### Near Term

- [x] Replace `pihole` with `blocky`.
- [x] NixOS 26.11 upgrade on `blahaj`.
  - [x] Podman 6 migration on `blahaj`.
- [x] Migrate Home Manager from standalone to a NixOS / nix-darwin module on all systems.
- [x] Standardize on `nixos-unstable` as the single package source for all systems.
- [x] Make ssh forwarding work on `Schooner`.
- [ ] Extract some common variables out like the container registry to use.
- [x] Setup second server once it arrives

### Longer Term

> [!NOTE]
> No timeline on any of this.

- [ ] Open up some services?
  - [ ] 2FA/Oauth/both?
  - [ ] Blog?
- [ ] Look at migrating to the [dendritic pattern](./docs/reference/flake-refactor.md).
- [ ] Look at setting up postgresql
- [ ] Look at migrating to kubernetes (k3s?) or just using Pods in podman
- [ ] Migrate [starfeed](https://github.com/AtomicMegaNerd/starfeed) to my [Forgejo](./docs/services/forgejo.md) instance with CI/CD while using GitHub as a mirror.

## More Information

- [Services](./docs/services/services.md) Overview of services running on my homelab.
- [DNS Setup](./docs/infra/dns.md) How we setup DNS internally and externally.
- [Internal TLS](./docs/infra/tls-internal.md) Setting up trusted TLS certificates for internal services.
- [Podman](./docs/infra/podman.md) Podman network and container DNS.
- [Secrets](./docs/infra/secrets.md) Managing secrets with `agenix` and `op`.
- [Home Manager](./docs/reference/home-manager.md) Stuff I learned about `home-manager` that is worth remembering.
- [Docker Sandbox](./docs/tools/sbx.md) I run all my LLM Agents in Docker Sandbox.
- [AGENTS.md](./AGENTS.md) Information for the bots.
- [LICENSE](./LICENSE) MIT license.

### Nix Learning Docs

The following documents track my Nix learning journey:

- [Nix Language](./docs/learning/nix-language.md)
- [Nix Modules](./docs/learning/nix-modules.md)
- [Nix Flakes](./docs/learning/nix-flakes.md)
