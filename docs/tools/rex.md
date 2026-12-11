# Rex

Rex is a terminal multiplexer that is agent aware. It supports a Lua API and we made a library for it at [amn_rex_lib.lua](../../static/common/rex/amn_rex_lib.lua). Each host needs an `init.lua` file that pulls in this library.

## Deploy

### Nix

```sh
nh home switch .
rex config reload
```

### WorkMBP (non-Nix)

```sh
DOTFILES="$HOME/path/to/dotfiles" # replace with the checkout's absolute path
ln -s "$DOTFILES/static/hosts/workmbp/rex/init.lua" "$HOME/.config/rex/init.lua"
ln -s "$DOTFILES/static/common/rex/amn_rex_lib.lua" "$HOME/.config/rex/amn_rex_lib.lua"
rex config reload
```

### Exporting the Skill to `~/.agents/skills`

```sh
rex skill setup
```

## AtomicMegaNerd Rex Lua Library - `amn_rex_lib`

Each method takes a single opts table.

### `amn.open_floating_tui_app({ app, key })`

Opens `app` at the working directory in a floating pane.

| Option | Type   | Description                          |
| ------ | ------ | ------------------------------------ |
| `app`  | string | Program to run.                      |
| `key`  | string | Keybinding that triggers the action. |

### `amn.open_right_split_tui_app({ app, key })`

Opens `app` at the working directory in a pane to the right of the invoking one.

| Option | Type   | Description                          |
| ------ | ------ | ------------------------------------ |
| `app`  | string | Program to run.                      |
| `key`  | string | Keybinding that triggers the action. |

### `amn.new_rex_workspace({ tab_names, key })`

Creates a session at the working directory, labeled with the cwd, with one shell tab per name.

| Option      | Type     | Description                          |
| ----------- | -------- | ------------------------------------ |
| `tab_names` | string[] | Names for the shell tabs.            |
| `key`       | string   | Keybinding that triggers the action. |

### `amn.new_remote_workspace({ agent_socket?, tab_names, key })`

Asks for a remote host, creates a session with specified tabs and ssh agent forwarding.

| Option         | Type     | Description                                                       |
| -------------- | -------- | ----------------------------------------------------------------- |
| `agent_socket` | string   | Unix socket of the agent to forward. Defaults to `SSH_AUTH_SOCK`. |
| `tab_names`    | string[] | Names for the shell tabs.                                         |
| `key`          | string   | Keybinding that triggers the action.                              |

## Example `init.lua` Files

| File                                                                             | Machine  | Agent forwarded                     |
| -------------------------------------------------------------------------------- | -------- | ----------------------------------- |
| [`static/hosts/Schooner/rex/init.lua`](../../static/hosts/Schooner/rex/init.lua) | Schooner | 1Password, passed as `agent_socket` |
| [`static/hosts/workmbp/rex/init.lua`](../../static/hosts/workmbp/rex/init.lua)   | workmbp  | macOS ssh-agent via `SSH_AUTH_SOCK` |

## iOS App

The iOS app only supports the plain `hmac-sha2-256` SSH MAC, so blahaj's sshd offers it via `services.openssh.settings.Macs` in [configuration.nix](../../nix/hosts/blahaj/configuration.nix). Remove that entry once the app supports EtM.

## Links

- [Rex docs](https://www.superlogical.com/rex/docs)
- [Rex Lua API](https://www.superlogical.com/rex/docs/reference/lua.md)
