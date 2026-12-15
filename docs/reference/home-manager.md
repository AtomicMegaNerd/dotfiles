# Home Manager configuration

Reference information on [Home Manager](https://github.com/nix-community/home-manager)

## DAG ordering for ordered settings

Some applications (like OpenCode) use JSON objects where key order matters for evaluation. For example, OpenCode's permission rules use "last matching rule wins" semantics.

To deal with this Home Manager provides `lib.hm.dag.entryAfter` to enforce ordering:

```nix
external_directory = {
  "~/.config/fish/**" = "allow";
  "~/.config/fish/conf.d/credentials.fish" = lib.hm.dag.entryAfter [ "~/.config/fish/**" ] "deny";
};
```

When any sibling in an attribute set uses DAG ordering, the entire set gets topologically sorted.

## Migration from standalone

Home Manager runs as a module of NixOS / nix-darwin (`home-manager.users.rcd` via the shared
wrapper in [flake.nix](../../flake.nix)). Changes are applied by `nh os switch` / `nh darwin
switch`, never `home-manager switch`.

When a host moves from the old standalone setup, the first integrated switch takes over the
per-user Home Manager profile — no manual step is needed before or during the switch.

### Cleanup after the first integrated switch

Old standalone Home Manager generations remain in the per-user profile. Inspect and delete
them, then garbage collect:

```fish
nix-env -p /nix/var/nix/profiles/per-user/rcd/profile --list-generations
nix-env -p /nix/var/nix/profiles/per-user/rcd/profile --delete-generations old
nh clean all
```

If the host's standalone Home Manager stored its profile under `~/.local/state/nix/profiles`
(depending on the Home Manager version), clean up the `home-manager*` profiles there the same
way.

### macOS login shell gotcha

`users.users.<name>.shell` is applied with `dscl . -create`, which is a **no-op when
`UserShell` already exists** in Directory Services. A Mac whose login shell points into the
old standalone profile (`~/.nix-profile/bin/fish`) therefore keeps the dead path after the
first integrated switch. Fix it once, and future rebuilds keep it:

```fish
sudo dscl . -change /Users/rcd UserShell "/Users/rcd/.nix-profile/bin/fish" "/run/current-system/sw/bin/fish"
```

Under module mode the user's Home Manager packages live at `/etc/profiles/per-user/<user>`,
so the old `~/.nix-profile` symlink can be removed during cleanup.
