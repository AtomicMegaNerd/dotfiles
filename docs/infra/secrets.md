# Managing Secrets With `agenix`

We use [agenix](https://github.com/ryantm/agenix) to manage the secrets in our flake so that we can safely store encrypted secrets in git. The following SSH keys are used to encrypt/decrypt:

| 1Password item                                | Key                      | Deployed to                                       |
| --------------------------------------------- | ------------------------ | ------------------------------------------------- |
| `op://Private/RCD 2022 SSH Key/private key`   | User key for `Schooner`  | Never stored — used to edit secrets on `Schooner` |
| `op://Private/Blahaj Host Key/private key`    | Host key for `blahaj`    | `/etc/ssh/ssh_host_ed25519_key` on `blahaj`       |
| `op://Private/Blavingad Host Key/private key` | Host key for `blavingad` | `/etc/ssh/ssh_host_ed25519_key` on `blavingad`    |

> [!NOTE]
> We may want to switch to post-quantum algorithm when that becomes feasible.

## Creating/Editing Secrets

Before creating a secret we must add an entry to [agenix-rules.nix](../../secrets/agenix-rules.nix). Note that we need an entry for each secret:

```nix
let
  user = builtins.readFile ../static/certs/rcd_pub_key;
  blahaj = builtins.readFile ../static/hosts/blahaj/blahaj_pub_key;
  blavingad = builtins.readFile ../static/hosts/blavingad/blavingad_pub_key;
in
{
  "secret1.age".publicKeys = [
    user
    blahaj
  ];

  "secret2.age".publicKeys = [
    user
    blahaj
  ];

  # ... more secrets
}
```

On `Schooner` we create/edit secrets using our private SSH key pulled from 1Password:

```fish
cd secrets
agenix -e <name>.age -i (op read "op://Private/RCD 2022 SSH Key/private key" | psub)
```

We can then refer to the secret in our flake with code like this (path shown from `nix/hosts/<host>/`):

```nix
thing = {
  # Other nix stuff
  age.secrets.<name>.file = ../../../secrets/<name>.age;
};
```

## User Passwords

Here is the procedure:

- Generate the hash (prompts once for the password; copy the `$6$...` output):

  ```fish
  nix run nixpkgs#mkpasswd -- -m sha-512
  ```

  > [!NOTE]
  > This generates a salted hash with format `$6$SALT$PASSWD` so the output will be different each time.

  If you copy the SALT between the '$'s you can then pass this as an argument and re-enter your password.

  ```fish
  nix run nixpkgs#mkpasswd -- -m sha-512 -S SALT
  ```

- Create the secret and paste the hash (salt and all) as its content:

  ```fish
  cd secrets
  agenix -e USER-password.age -i (op read "op://Private/RCD 2022 SSH Key/private key" | psub)
  ```

- Apply it on each host's `configuration.nix` (the module needs a `config` argument):

  ```nix
  age.secrets.USER-password.file = ../../../secrets/USER-password.age;

  users.users.USER = {
    # ...
    hashedPasswordFile = config.age.secrets.USER-password.path;
  };
  ```

- Rebuild each host (`nh os switch .`). To rotate: edit the secret, rebuild.

> [!WARNING]
> Because the password is declarative, running `passwd` on a host only changes the shadow file until the next reboot or rebuild.

## Onboarding a New Host

A host must be able to decrypt secrets at its very first activation, so its host key exists before the first boot. We generate it ourselves and deliver it during provisioning.

### Creating the Host Key

Create an SSH key item in 1Password named `<Host> Host Key`. 1Password is the only place the private key is stored outside the hosts. Copy the item's public key into the repo at `static/hosts/<host>/<host>_pub_key` so [agenix-rules.nix](../../secrets/agenix-rules.nix) can reference it:

```nix
  <host> = builtins.readFile ../static/hosts/<host>/<host>_pub_key;
```

Add the new binding to the `publicKeys` of every secret the host must decrypt.

### Re-Encrypting Secrets for the New Host

Open each affected secret with the edit command from Creating/Editing Secrets and save — agenix preserves the plaintext and re-encrypts the file to the current recipients. No key is ever stored outside 1Password and the hosts.

### Delivering the Host Key at Provisioning

[nixos-anywhere](https://github.com/nix-community/nixos-anywhere/blob/main/docs/howtos/secrets.md) places the host key into `/etc/ssh` during provisioning via `--extra-files`, so the new machine can decrypt secrets at first activation:

```fish
set temp (mktemp -d)
mkdir -p $temp/etc/ssh
op read "op://Private/<Host> Host Key/private key" > $temp/etc/ssh/ssh_host_ed25519_key
op read "op://Private/<Host> Host Key/public key" > $temp/etc/ssh/ssh_host_ed25519_key.pub
chmod 600 $temp/etc/ssh/ssh_host_ed25519_key
nix run github:nix-community/nixos-anywhere -- --extra-files $temp --flake .#<host> root@<installer-ip>
```

After the reboot, ssh in as `rcd` and the password from the secret is live; `sudo` prompts for it as usual.

> [!WARNING]
> If the host key delivery fails, the first boot degrades: agenix warns but continues, then userborn fails to read `hashedPasswordFile`, leaving `rcd` without a password — ssh still works with your key, but sudo needs console recovery. Confirm the key landed (`ls -l /etc/ssh/ssh_host_ed25519_key` at the console) before assuming success.

## Re-Deploying a NixOS Host

[nixos-anywhere](https://github.com/nix-community/nixos-anywhere/blob/main/docs/howtos/secrets.md) re-provisions a NixOS host from the flake. `--copy-host-keys` carries the existing `/etc/ssh/ssh_host_*` keys across the reinstall, so the host keeps its identity and can still decrypt agenix secrets after the reboot. This is NixOS only — nix-darwin hosts are updated with `nh darwin switch` and are never re-provisioned this way.

At the console, boot the installer USB, then:

```fish
sudo systemctl start sshd
sudo passwd root
```

From Schooner:

```fish
nix run github:nix-community/nixos-anywhere -- --copy-host-keys --flake .#<host> root@<installer-ip>
```
