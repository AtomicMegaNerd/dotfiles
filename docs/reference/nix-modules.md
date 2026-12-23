# Nix Modules Primer

## What a Nix module is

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

## How modules communicate

- A module declares options (`mkOption` with a type, `mkEnableOption`)
- Every module can define values for the same option
  - Definitions merge according to the option's type
  - Precedence ladder: `mkDefault` < plain value < `mkForce`; `mkIf` gates definitions on a condition
  - This merging is the whole trick - unrelated modules each contribute to one shared attrset (e.g. nixpkgs modules all feed `systemd.services`)
- Modules receive arguments from the module system
  - Standard: `config`, `pkgs`, `lib`
  - Extra: passed per-host via `specialArgs` (e.g. `self`), or injected into all modules via `_module.args`

## Flake wiring

- NixOS: `nixosConfigurations = lib.nixosSystem { modules = [...]; specialArgs = {...}; }`
- nix-darwin: `darwinConfigurations = nix-darwin.lib.darwinSystem { modules = [...]; }`
- Home Manager runs as a module of NixOS/nix-darwin (our setup) or standalone (`home-manager switch`)
  - see [home-manager.md](./home-manager.md)
- Reusable modules can be exposed as flake outputs: `nixosModules.<name>`
  - the mechanism behind Mic92's `nixosModules/default.nix` being importable as `self.nixosModules.default`

## References

- [nix.dev: Module system tutorial](https://nix.dev/tutorials/module-system/) - [a basic module](https://nix.dev/tutorials/module-system/a-basic-module/), [deep dive](https://nix.dev/tutorials/module-system/deep-dive)
- [NixOS manual: Writing NixOS modules](https://nixos.org/manual/nixos/unstable/#sec-writing-modules)
- [NixOS Wiki: NixOS modules](https://wiki.nixos.org/wiki/NixOS_modules)
- [Home Manager manual: writing modules](https://nix-community.github.io/home-manager/writing-modules.html)
