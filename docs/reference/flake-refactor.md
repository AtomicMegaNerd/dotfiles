# The Great December 2026 Flake Refactor

Your job is to help me, who is not a Nix expert, understand the best way to prepare this flake for a second home server (`blavingad`) while decoupling services from `blahaj`. This represents a refactoring of my flake.

> [!IMPORTANT]
> Because this is my home lab and my hobby coding time, my priorities are (in order):
>
> 1. Having fun
> 2. Learning
> 3. Understanding what I am building
> 4. Correctness

## Requirements

> [!IMPORTANT]
> Only the human is allowed to modify this section.

- I need to understand the implementation we build - no exceptions. See [nix-basics.md](./nix-basics.md) for my current level of understanding.
- You present options that are known good patterns in Nix and can point to examples or references proving such
- I select options and do the thinking
- All services need to be abstracted from their hosts so they can be activated on any server in the flake
- Annotated code examples are a must
- Short concise responses are really important. Conversational back and forth is strongly preferred to long walls of text.
- We are in research mode. Until I say so never suggest we start implementing.
- Adapt all examples you pull to my flake so I have context okay! Include `blavingad` where relevant even if not implemented yet.

## Module primer

### What a Nix module is

- A Nix file that is a function
  - Takes an attrset (`{ config, pkgs, lib, ... }`) argument
  - Returns an attrset with up to three parts
    - `imports` (other modules)
    - `options` (declarations)
    - `config` (definitions)
- A NixOS system is a set of modules evaluated together; `configuration.nix` is one of them
- The Nix module system evaluates modules with [lib.evalModules](https://github.com/NixOS/nixpkgs/blob/master/lib/modules.nix)
  - NixOS, [Home Manager](https://nix-community.github.io/home-manager/), and [nix-darwin](https://nix-darwin.github.io/nix-darwin/manual/) are separate tools built on this module system

### How modules communicate

- A module declares options (`mkOption` with a type, `mkEnableOption`)
  - every module can define values for the same option; definitions merge according to the option's type
- Precedence ladder: `mkDefault` < plain value < `mkForce`; `mkIf` gates definitions on a condition
- This merging is the whole trick - unrelated modules can each contribute to one shared attrset (e.g. nixpkgs modules all feed `systemd.services`)
- Module arguments (`config`, `pkgs`, `lib`, `specialArgs`-passed values like `self`) are what the module system hands each module; `_module.args` injects extra args into all modules

### Flake wiring

- `nixosConfigurations = lib.nixosSystem { modules = [...]; specialArgs = {...}; }` - NixOS
- `darwinConfigurations = lib.darwinSystem { modules = [...]; }` - nix-darwin
- Home Manager as a NixOS/nix-darwin module (our setup) vs standalone (`home-manager switch`) - see [home-manager.md](./home-manager.md)
- Reusable modules can be exposed as flake outputs: `nixosModules.<name>` - the mechanism behind Mic92's `nixosModules/default.nix` being importable as `self.nixosModules.default`

### Where to look things up

- [NixOS manual: Writing NixOS modules](https://nixos.org/manual/nixos/unstable/#sec-writing-modules)
- [NixOS Wiki: NixOS modules](https://wiki.nixos.org/wiki/NixOS_modules)
- [Home Manager manual: writing modules](https://nix-community.github.io/home-manager/writing-modules.html)
- [NixOS options search](https://search.nixos.org/options) - HM/nix-darwin options are browsable in their manuals

## Patterns

> [!IMPORTANT]
> LLM Instructions
>
> 1. Find relevant examples from Nix thought leaders.
> 2. Adapt the example and explain it simply so I can understand
> 3. Keep the exact structure of their setup and explain why they use that structure
> 4. Adapt host names and services to my flake to give me context - without ruining or changing the structure that they use.
> 5. The goal here is to think at a high level.
> 6. The annotated Nix code does not need to be complete, focus on teaching how each pattern works not on getting into nitty gritty details right now.

The following are a list of Nix Patterns that the LLM is finding for me to consider:

---

### Import-as-declaration

- A service only one host runs lives in that host's folder
- A service every host runs is imported by the front door
- Other shared modules in `nixosModules/` are opt-in: hosts import them by relative path when wanted
- Shared modules can read the fleet inventory via `_module.args`
- Host facts (addresses, disk layout, hardware) live in per-host modules; the generator also picks up a per-host `disko.nix` and `facter.json` by convention
- Network-wide facts live in a fleet inventory injected into every module via `_module.args.fleet`; mesh address facts come from an external inventory library (kartei) imported by the front door
- Adding a service to `blahaj` is as simple as importing its module

Mic92 splits modules into shared and host-only. Adapted to our flake:

```text
nix
├── nixosModules/            # shared base + shared modules
│   ├── default.nix          #   front door, imported by every host
│   ├── blocky.nix           #   front-door service: runs on BOTH hosts
│   ├── beszel.nix           #   opt-in shared module: hosts import it when wanted
│   ├── sshd.nix
│   └── root-ca.nix
└── hosts/
    ├── blahaj/
    │   ├── configuration.nix
    │   └── modules/
    │       └── freshrss.nix   # host-only service
    └── blavingad/
        └── configuration.nix
```

Each file from the tree, in tree order:

```nix
# nix/nixosModules/default.nix - front door, imported by every host
{
  self,
  ...
}:
{
  # Base settings every host gets.
  # His front door centralizes neither allowUnfree nor nix settings - they live
  # in sibling modules. Ours centralizes them, matching how our flake already works.
  nixpkgs.config.allowUnfree = true;

  nix = {
    channel.enable = false;
    settings.experimental-features = [ "nix-command" "flakes" ];
  };

  # The inventory becomes readable by every module (his sshd module builds
  # knownHosts from fleet.sshd.domains this way):
  _module.args.fleet = import ../fleet.nix;

  imports = [
    self.inputs.agenix.nixosModules.default   # external module, currently listed per host in flake.nix
    ./sshd.nix                                # ssh hardening (currently inline in blahaj)
    ./root-ca.nix                             # your rcd root CA (currently inline in blahaj)
    ./blocky.nix                              # front-door service: every host runs blocky
  ];
}
```

```nix
# nix/nixosModules/sshd.nix - shared module, refactored out of blahaj's configuration.nix
{
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    PermitRootLogin = "no";
    # ...
  };
}
```

```nix
# nix/nixosModules/beszel.nix - opt-in shared module: hosts import it by relative path when wanted
{
  virtualisation.oci-containers.containers.beszel-hub = {
    image = "henrygd/beszel:0.21.2";
    # ...
  };
}
```

```nix
# nix/hosts/blahaj/modules/freshrss.nix - host-only service; only blahaj imports it
let
  freshRssVersion = "1.31.0";
in
{
  virtualisation.oci-containers.containers.freshrss = {
    image = "freshrss/freshrss:${freshRssVersion}";
    volumes = [
      "/etc/freshrss/data:/var/www/FreshRSS/data"
      "/etc/freshrss/extensions:/var/www/FreshRSS/extensions"
    ];
    environment = {
      TZ = "America/Edmonton";
      CRON_MIN = "15,45";
    };
  };
}
```

```nix
# nix/hosts/blahaj/configuration.nix
{
  imports = [
    self.nixosModules.default          # front door: agenix, sshd, root CA, blocky
    ../../nixosModules/beszel.nix      # opt-in shared module: only blahaj imports it

    ./modules/freshrss.nix             # host-only service
  ];

  networking.hostName = "blahaj";
}
```

- When a second host needs a host-only module, refactor it into `nixosModules/` and have the second host import it:

```text
nix/hosts/blahaj/modules/freshrss.nix  ->  nix/nixosModules/freshrss.nix
```

- The fleet file is an inventory, not just a host list - his carries tags, deploy targets, ssh domains, wireguard mesh, and backup facts, and is read by the generator, the secrets manifest, and every shared module:

```nix
# nix/fleet.nix - fleet inventory
{
  hosts = {
    blahaj = { /* ... */ };
    blavingad = { /* ... */ };
  };
  darwinHosts = { Schooner = { /* ... */ }; };
}

# data -> nixosConfigurations
nixosConfigurations = lib.mapAttrs (name: _:
  nixpkgs.lib.nixosSystem {
    specialArgs = { inherit self; };                 # lets host configs use self.nixosModules.default
    modules = [
      ./${name}/configuration.nix                     # host file found by name
      { networking.hostName = lib.mkDefault name; }   # hostname derived from the list
    ]
    ++ lib.optional (builtins.pathExists ./${name}/disko.nix) ./${name}/disko.nix;   # disk layout by convention
  }) fleet.hosts;
```

His generator also sets `hardware.facter.reportPath` from `./${name}/facter.json` when that file exists. Darwin hosts are generated separately with `nix-darwin.lib.darwinSystem`, same `mapAttrs` shape.

- Host addresses are declared as options with defaults in a host-local module; other modules read them instead of hardcoding:

```nix
# nix/hosts/blahaj/network.nix
options.networking.blahaj.ipv4.address = lib.mkOption {
  type = lib.types.str;
  default = "192.168.1.232";     # blahaj's address lives WITH blahaj
};
# elsewhere: config.networking.blahaj.ipv4.address
```

- [Mic92/dotfiles](https://github.com/Mic92/dotfiles) - [machines/eve/configuration.nix](https://raw.githubusercontent.com/Mic92/dotfiles/main/machines/eve/configuration.nix), [machines/default.nix](https://raw.githubusercontent.com/Mic92/dotfiles/main/machines/default.nix), [machines/eve/modules/network.nix](https://raw.githubusercontent.com/Mic92/dotfiles/main/machines/eve/modules/network.nix)
- Inventory layers in his repo: [machines/fleet.nix](https://raw.githubusercontent.com/Mic92/dotfiles/main/machines/fleet.nix) (in-repo, injected via `_module.args.fleet`) and [krebs/kartei](https://github.com/krebs/kartei) (external flake input, mesh addresses, imported by the front door for every host)
