# Docker Sandboxes (sbx)

Docker Sandboxes are a new technology from Docker that allows agentic harnesses to run in Linux microVMs. It has a command-line tool that is called `sbx`. Docker Sandboxes support local and cloud workflows. This document will focus on the local workflow.

## Getting Started

### Installation

We add the following to [darwin.nix](../../nix/hosts/Schooner/darwin.nix):

```nix
  homebrew = {
    enable = true;
    taps = [
      # Other stuff....
      {
        name = "docker/tap";
        trusted = true;
      }
    ];
    # Other stuff...
    casks = [
      "docker/tap/sbx" # Docker Sandbox
    ];
    # Other stuff...
  };
```

Then we apply it:

```sh
nh darwin switch
```

### Disable Telemetry and Login

```sh
# Disable Telemetry
sbx settings set telemetry.disabled true
sbx daemon restart

# Authentication is a requirement
sbx login # You need a free Docker account
```

### Authenticating to OpenCode

> [!WARNING] custom secrets in `sbx` are experimental, things may change.

Generate an API key on OpenCode's website then replacing OPENCODE_API_KEY in the quotes with the key you just made:

```sh
printf '%s' "OPENCODE_API_KEY" | sbx secret set-custom \
  --host opencode.ai \
  --env OPENCODE_API_KEY \
  --value-stdin

# Verificatation
sbx secret ls --host opencode.ai
sbx secret ls --env-name OPENCODE_API_KEY
```

### Authenticating to GitHub MCP

```sh
gh auth token | sbx secret set mcp:github:token
sbx mcp add github \
            --url https://githubcopilot.com \
            --header 'Authorization: Bearer ${token}'
```

Then add the following to each sandbox env that wants to use this MCP. Do not add the MCP to the mcp section of the YAML in this case because we had to create it globally beforehand:

```yaml
lifecycle:
  postCreate:
    - name: Connect host MCP registrations
      command: |
        set -eu
        sbx mcp load github --sandbox "$SBX_SANDBOX_NAME"
      timeout: 3m
```

### Registering to Superlogical MCP

```sh
sbx mcp add superlogical \
  --url https://www.superlogical.com/rex/community-mcp \
  --disable-http2
```

It will take you to a browser. Once authenticated the OAuth credential will be stored globally in sbx.

> [!NOTE]
> `--disable-http2` avoids intermittent `connection closed: client is closing` tool call failures with this server. See [MCP server streams stall](https://docs.docker.com/sandboxes-cli/troubleshooting/#mcp-server-streams-stall).

### Authenticating to Context7 MCP

```sh
sbx mcp auth status context7
sbx mcp auth context7
```

It will take you to a browser. Once authenticated the OAuth credential will be stored globally in sbx.

### Importing Skills into Docker Sandboxes

```sh
sbx skills import
```

This will import the skills found at `~/.agents/skills/` into a RO mount into each sandbox.

> [!NOTE]
> Sandboxes only see these skills when restarted.

### Set Network Policy

> [!NOTE]
> Usually this is not required as you add the network access rules you need to your [kits](../../sbx/kits/).

```sh
sbx policy init balanced

# Sadly we need separate rules for the base domain and sub-domains. Neither rule covers the other case.
sbx policy allow network "*.superlogical.com"
sbx policy allow network superlogical.com
sbx policy allow network "*.nixos.org"
sbx policy allow network skills.sh
```

## Managing Sandbox Environments

Each project repository will have 1 sandbox per agent (opencode, pi, etc). Schooner defines an `sbxagent` fish function ([fish.nix](../../nix/fish.nix)) that wraps `sbx env create` and `sbx env rm`, naming the sandbox after the current directory:

```fish
cd dotfiles # you use zoxide right?
sbxagent create opencode
sbxagent create pi # If you want pi

# To run the sandbox you just created
sbx run --name dotfiles-opencode
```

To delete the sandbox if you make changes:

```fish
cd dotfiles
sbxagent rm opencode
sbxagent rm pi # If you want pi
```

`sbxagent` resolves the env file to `$NH_FLAKE/sbx/envs/<agent>.sbxenv.yaml` (the flake path set by `programs.nh.flake` in [hm_base.nix](../../nix/hm_base.nix)) and fails if it does not exist. Adding an agent means adding `<agent>.sbxenv.yaml` there.

## Architecture

Docker Sandboxes run an agentic harness inside an isolated Linux microVM. Each sandbox has its own filesystem, network path, and Docker Engine. See [architecture](https://docs.docker.com/ai/sandboxes/architecture/) and [isolation layers](https://docs.docker.com/ai/sandboxes/security/isolation/).

### Workspace options

- **Direct mount**: The sandbox works on the actual host directory. Changes appear immediately on the host. This is convenient, but the agent can modify or delete files there.
- **Clone mode**: The host repository is mounted read-only, and the agent works in a private clone inside the sandbox. Its commits can be fetched back to the host.
- **Mountless**: No host workspace is mounted. Files stay inside the sandbox.

## Kits

Kits are what allow a user to customize their sandboxes. A kit can define an entire sandbox environment (**Workload**) or add something to an existing one (**Mixin**).

> [!NOTE]
> A kit packages software and configuration for a sandbox.

Kits can:

- Publish a custom agent.
- Include the tools needed for that agent
- Share linter rules, editor settings, helper scripts, etc.
- Connect the agent to services via creds and package repositories.
- Initialize the sandbox and run supporting services as needed.

### Workload

- `workload` is an environment that is passed to `sbx create` or `sbx run` and is the environment and command to execute (agent or shell)
- A `mixin` is an additional set of tools that is added via the `--kit` switch.

### Kit Sets

These combine kits in a set that can be published and re-used.

### Resources

- List of [Verified Sandbox Kits](https://hub.docker.com/search?type=sbx_kit&badges=verified_publisher)
- Guide for [Authoring Kits](https://docs.docker.com/ai/sandboxes/customize/author/)

## Sandbox environment files (Experimental)

> [!WARNING]
> This feature is currently experimental.

See [Environment files](https://docs.docker.com/ai/sandboxes/configuration/environment-files/). This file defines:

- The agent
- Workspace
- Kits to use
- Options
- Lifecycle commands

Example:

```yaml
schemaVersion: "1"
name: web-app
agent: opencode
workspace: ./web-app

kits:
  - docker.io/sbx/playwright:latest

env:
  NODE_ENV: test

ports:
  - sandbox: 3000
    host: 3000
```

See [Environment Files Reference](https://docs.docker.com/ai/sandboxes/configuration/environment-files/#file-reference) for all available options.

### Basic Usage

The recommendation is to keep the env outside of the mount.

```text
web-app-env/
├── sbxenv.yaml
└── web-app/ # <- project is in here
```

From `web-app-env` run:

```sh
sbx env run
```

> [!NOTE]
> To use an environment file, pass its path to sbx env. If you pass a directory, sbx looks for `sbxenv.yaml` inside it. If you don't pass a path, sbx looks in the directory you run the command from and loads your user defaults, if present.

### Multiple Agents in a Project

> [!NOTE]
> I am not crazy about this suggested structure, but I still made note of it here.

```text
web-app-env/
├── sbxenv-opencode.yaml
├── sbxenv-pi.yaml
└── web-app/ # <- project is in here
```

From `web-app-env` run:

```sh
sbx env run sbxenv-opencode.yaml
sbx env run sbxenv-pi.yaml
```

### Commands

| Command                                      | Description                                                                                   |
| -------------------------------------------- | --------------------------------------------------------------------------------------------- |
| `sbx env plan [PATH...]`                     | Shows what applying the environment would change, without changing or approving it.           |
| `sbx env run [PATH...] [-- ARG...]`          | Applies the approved plan, creates the environment if needed, and attaches.                   |
| `sbx env create [PATH...]`                   | Applies the approved plan and creates the environment without attaching.                      |
| `sbx env exec [PATH...] -- COMMAND [ARG...]` | Runs a command in the environment; offers to create a missing sandbox when run interactively. |
| `sbx env rm [PATH...]`                       | Shows a destroy plan, then removes the sandbox and resources named in the plan.               |

#### Example Commands

```sh
sbx env create --name web-app-test
sbx env exec --name web-app-test -- npm test
sbx env rm --name web-app-test
```

### User Defaults

```yaml
schemaVersion: "1"
agent: opencode
workspace: ${{ env.projectDir }}
```

This will run sbx against the directory you mount from. The project config overwrites the user config according to these [merge rules](https://docs.docker.com/ai/sandboxes/configuration/environment-files/#combine-team-defaults-and-personal-settings).
