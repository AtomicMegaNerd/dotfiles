# rcd-nix kit

Single-user nix for the sbx agent, plus the `docker-sandbox` profile
(fd, bat, fish, and the format/lint tooling) from this kit's own flake, baked to `/opt/sbx-nix` and
installed into the agent's nix profile. The workload image already
ships rg, jq, tree, curl, wget, git, gh.

| File                 | Purpose                                    |
| -------------------- | ------------------------------------------ |
| `rcd-nix.yaml`       | kit descriptor and lifecycle               |
| `rcd-nix.dockerfile` | nix-installer image, bakes flake + fish    |
| `nix.conf`           | nix config (`/etc/nix/nix.conf`)           |
| `flake.nix`          | `packages.docker-sandbox`                  |
| `flake.lock`         | nixpkgs pin, `nix flake update` to bump    |
| `static/`            | conf.d baked into the agent's fish config  |
