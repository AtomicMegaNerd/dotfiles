# Rex

Rex is a terminal multiplexer that is agent aware. It supports a Lua API and we made a library for it at [amn_rex_lib.lua](../../static/common/rex/amn_rex_lib.lua). Each host needs an `init.lua` file that pulls in this library.

## Deploy

### Nix

```sh
nh darwin switch .
rex config reload
```

### Exporting the Skill to `~/.agents/skills`

```sh
rex skill setup
```

## Tests

The library's tests live beside it at [`amn_rex_lib_test.lua`](../../static/common/rex/amn_rex_lib_test.lua), vendored [LuaUnit](../../static/common/rex/vendor/luaunit.lua) and all. Run from that directory (`rex do` resolves paths relative to it):

```sh
cd static/common/rex
rex do amn_rex_lib_test.lua
```

## AtomicMegaNerd Rex Lua Library - `amn_rex_lib`

Each method takes a single opts table.

### `amn.toggle_floating_tui_app({ app, key })`

Opens `app` at the working directory in a floating pane.

| Option | Type   | Description                          |
| ------ | ------ | ------------------------------------ |
| `app`  | string | Program to run.                      |
| `key`  | string | Keybinding that triggers the action. |

### `amn.toggle_right_split_tui_app({ app, key })`

Opens `app` at the working directory in a pane to the right of the invoking one.

| Option | Type   | Description                          |
| ------ | ------ | ------------------------------------ |
| `app`  | string | Program to run.                      |
| `key`  | string | Keybinding that triggers the action. |

### `amn.new_rex_workspace({ session_tabs, key })`

Creates a session at the specified directory, labeled with the cwd, with one shell tab per name.

| Option         | Type           | Description                          |
| -------------- | -------------- | ------------------------------------ |
| `session_tabs` | `SessionTab[]` | Names for the shell tabs.            |
| `key`          | string         | Keybinding that triggers the action. |

### `amn.new_remote_workspace({ agent_socket?, paths, session_tabs, key })`

Asks for a remote host, the path to open at, then creates a session with specified tabs and ssh agent forwarding.

| Option         | Type           | Description                                                       |
| -------------- | -------------- | ----------------------------------------------------------------- |
| `agent_socket` | string         | Unix socket of the agent to forward. Defaults to `SSH_AUTH_SOCK`. |
| `paths`        | string[]       | Paths on the remote host to offer.                                |
| `session_tabs` | `SessionTab[]` | Names for the shell tabs.                                         |
| `key`          | string         | Keybinding that triggers the action.                              |

## iOS App

The iOS app only supports the plain `hmac-sha2-256` SSH MAC, so blahaj's sshd offers it via `services.openssh.settings.Macs` in [configuration.nix](../../nix/hosts/blahaj/configuration.nix). Remove that entry once the app supports EtM.

## Links

- [Rex docs](https://www.superlogical.com/rex/docs)
- [Rex Lua API](https://www.superlogical.com/rex/docs/reference/lua.md)
