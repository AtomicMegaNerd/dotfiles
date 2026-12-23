# The Great December 2026 Flake Refactor

This document outlines the high level approaches I want to evaluate in refactoring my flake to make it more flexible for operating my home lab. I am adding a second server `blavingad` to my lab so this is a good time to see what's possible.

> [!IMPORTANT]
> Note to LLM 🤖: Your job is to help me, who is not yet a Nix expert, understand the best way to structure my flake going forward in a way that is flexible, well-engineered, simple, and easy to operate. Because this is my home lab and my hobby coding time, my priorities are (in order):
>
> 1. Having fun 😊
> 2. Learning 📚
> 3. Understanding what I am building 🧠
> 4. Correctness ✅

## Requirements

> [!IMPORTANT]
> Only the human is allowed to modify this section except for typos.

- I need to understand the implementation we build - no exceptions. See [nix-basics.md](./nix-basics.md) for my current level of understanding.
- I make all decisions, you help me to reason by exploring best practices from thought leaders in the Nix community.
- All services should be abstracted from their hosts so they can be activated on any server in the flake unless the complexity cost is very high.
- Annotated code examples are a must because I am aiming for understanding as a higher priority than just vibing out an implementation.
- Short concise responses are really important. Conversational back and forth is strongly preferred to long walls of text. I will reject long walls of text with "TLDR".
- We are in research mode. **Until I say so never suggest we start implementing**.
- Adapt all examples you pull to my flake so I have context okay! Include `blavingad` where relevant even if not implemented yet. **Adapating to my flake doesn't mean breaking the pattern**. It just means using hostnames and service names that I am familiar with.

## Nix Module Primer

### What a Nix module is

- A module is a function that takes an attribute set and returns an attribute set
- It may declare options, telling which attributes are allowed in the final outcome
- It may define values, for options declared by itself or other modules
- When evaluated by the module system, it produces an attribute set based on the declarations and definitions
  - The Nix module system evaluates modules with [lib.evalModules](https://github.com/NixOS/nixpkgs/blob/master/lib/modules.nix)
- A module's parts in code
  - `imports` (other modules)
  - `options` (declarations)
  - `config` (definitions)
- A NixOS system is a set of modules evaluated together; `configuration.nix` is one of them
  - NixOS, [Home Manager](https://nix-community.github.io/home-manager/), and [nix-darwin](https://nix-darwin.github.io/nix-darwin/manual/) are separate tools built on this module system

### How modules communicate

- A module declares options (`mkOption` with a type, `mkEnableOption`)
- Every module can define values for the same option
  - Definitions merge according to the option's type
  - Precedence ladder: `mkDefault` < plain value < `mkForce`; `mkIf` gates definitions on a condition
  - This merging is the whole trick - unrelated modules each contribute to one shared attrset (e.g. nixpkgs modules all feed `systemd.services`)
- Modules receive arguments from the module system
  - Standard: `config`, `pkgs`, `lib`
  - Extra: passed per-host via `specialArgs` (e.g. `self`), or injected into all modules via `_module.args`

### Flake wiring

- NixOS: `nixosConfigurations = lib.nixosSystem { modules = [...]; specialArgs = {...}; }`
- nix-darwin: `darwinConfigurations = nix-darwin.lib.darwinSystem { modules = [...]; }`
- Home Manager runs as a module of NixOS/nix-darwin (our setup) or standalone (`home-manager switch`)
  - see [home-manager.md](./home-manager.md)
- Reusable modules can be exposed as flake outputs: `nixosModules.<name>`
  - the mechanism behind Mic92's `nixosModules/default.nix` being importable as `self.nixosModules.default`

### Where to look things up

- [nix.dev: Module system tutorial](https://nix.dev/tutorials/module-system/) - [a basic module](https://nix.dev/tutorials/module-system/a-basic-module/), [deep dive](https://nix.dev/tutorials/module-system/deep-dive)
- [NixOS manual: Writing NixOS modules](https://nixos.org/manual/nixos/unstable/#sec-writing-modules)
- [NixOS Wiki: NixOS modules](https://wiki.nixos.org/wiki/NixOS_modules)
- [Home Manager manual: writing modules](https://nix-community.github.io/home-manager/writing-modules.html)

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

The following is a list of Nix Patterns that the LLM is finding for me to consider:

---

### Import-as-declaration

- A service only one host runs lives in that host's folder
- A service every host runs is imported by the default module
- Other shared modules in `nixosModules/` are opt-in: hosts import them by relative path when wanted
- Shared modules can read the fleet inventory via `_module.args`
- Host facts (addresses, disk layout, hardware) live in per-host modules; the generator also picks up a per-host `disko.nix` and `facter.json` by convention
- Network-wide facts live in a fleet inventory injected into every module via `_module.args.fleet`; mesh address facts come from an external inventory library (kartei) imported by the default module
- Adding a service to `blahaj` is as simple as importing its module

Mic92 splits modules into shared and host-only. Adapted to our flake:

```text
nix
├── nixosModules/            # default module + shared modules
│   ├── default.nix          #   default module, imported by every host
│   ├── blocky.nix           #   default-module service: runs on BOTH hosts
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
# nix/nixosModules/default.nix - default module, imported by every host
{
  self,
  ...
}:
{
  # Base settings every host gets.
  # His default module centralizes neither allowUnfree nor nix settings - they live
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
    ./blocky.nix                              # default-module service: every host runs blocky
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
    self.nixosModules.default          # default module: agenix, sshd, root CA, blocky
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
- Inventory layers in his repo: [machines/fleet.nix](https://raw.githubusercontent.com/Mic92/dotfiles/main/machines/fleet.nix) (in-repo, injected via `_module.args.fleet`) and [krebs/kartei](https://github.com/krebs/kartei) (external flake input, mesh addresses, imported by the default module for every host)

---

### Srvos Profiles Pattern

- [srvos profiles](https://github.com/nix-community/srvos) - a host as a stack of named profiles (`server`, `hardware-*`, `mixins-*`); same philosophy as import-as-declaration, formalized for reuse across many servers

---

### Declare and Aggregate Pattern

- Declare-and-aggregate (options) - services declare facts via custom options; shared consumer modules (Caddy, restic) read the merged result; reference: [nixcloud/webservices reverse-proxy module](https://github.com/nixcloud/nixcloud-webservices/blob/master/modules/services/reverse-proxy/default.nix) and nixpkgs modules feeding `systemd.services`; in-repo precedent: `nix/options.nix`

---

### Dendritic Pattern

- [Dendritic pattern](https://github.com/mightyiam/dendritic) - everything is a flake-parts module, auto-imported with [vic/import-tree](https://github.com/vic/import-tree) (no literal path imports), so files move freely; not implemented in this flake, planned for the future

#### Examples

- [mightyiam/infra](https://github.com/mightyiam/infra) - the author's own infra
- [vic/vix](https://github.com/vic/vix)
- [drupol/nixos-x260](https://github.com/drupol/nixos-x260) - with a [blog post](https://not-a-number.io/2025/refactoring-my-infrastructure-as-code-configurations/)
- [Horizon Haskell gitlab-ci](https://gitlab.horizon-haskell.net/nix/gitlab-ci)
- [GaetanLepage/nix-config](https://github.com/GaetanLepage/nix-config)
- [quasigod.xyz/nixconfig](https://tangled.org/quasigod.xyz/nixconfig)
- [opdavies/nix-config](https://git.oliverdavies.uk/opdavies/nix-config)
- [Eveeifyeve/Nix-Config](https://github.com/eveeifyeve/Nix-Config)

---

## Tools

- [krebs/kartei](https://github.com/krebs/kartei) - host-inventory library; a tool implementing the declarative-inventory pattern (Mic92 uses both: his own `fleet.nix` and kartei for mesh addresses); candidate tool for our LAN inventory
- [flake-parts](https://flake.parts) - framework for writing flake outputs as module-system modules; the usual vehicle for the dendritic pattern, also used by Mic92 (via adios-flake)
- [vic/import-tree](https://github.com/vic/import-tree) - auto-imports all Nix files in a tree; companion tool of the dendritic pattern

## LLM Notes to Self For Future Sessions

- Where we are: Pattern 1 (Import-as-declaration) is researched, adapted to this flake, and verified by three subagent verifiers who reached unanimous agreement; their corrections are applied. Patterns 2-4 are listed above and not yet explored. The human is studying the [nix.dev Module system tutorial](https://nix.dev/tutorials/module-system/) before proceeding.
- The target: a system that is well engineered, flexible, and easy to maintain - a learning curve is acceptable to get there. Judge every pattern against this.
- Typo fixes anywhere are always allowed.
- Example conventions:
  - Keep the source repo's structure exactly; only host and service names may differ
  - Adapt all names to this flake (blahaj, blavingad, Schooner, freshrss, blocky, beszel, backup); include blavingad even though it is not implemented yet
  - Annotated, incomplete teaching snippets; never propose complete configurations or code suggestions in this doc
  - Point-form facts; no slop comments (e.g. no "(= his ...)" provenance notes - provenance lives in the References)
  - Do not invent terms. Ask the human to select a term for any new concept that doesn't already have a standard term from the ecosystem.
- Verification rule: **Being misinformed is worse than being uninformed**. Verify every factual claim against the source repo before stating it; for contested facts spawn multiple verifier subagents and reconcile until unanimous, then report the joint verdict.
