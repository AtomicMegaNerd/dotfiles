# syntax=docker/dockerfile:1
# Single-user nix for the sandbox, installed by the NixOS nix-installer
# (https://github.com/NixOS/nix-installer -- the NG installer forked from
# Determinate Systems), pinned to a release and checksum-verified. The
# installer has no unprivileged Linux mode (--init none is root-only), so
# it runs as root in the build stage and the finished store is handed
# wholesale to UID 1000 (the `agent` user the sandbox runs as) with
# build-users-group emptied -- the single-user store this kit is designed
# around. Nothing else is baked: the agent's Home Manager configuration
# (fish, tools, LSP servers, opencode cli.json and agents) is built and
# activated from github:AtomicMegaNerd/dotfiles by a lifecycle hook when
# each sandbox is created. Project flakes (starfeed and friends) are
# consumed the same way, with `nix develop` inside the sandbox.
FROM ubuntu:26.04 AS nix
# The pin is the version authority: bumping the installer is editing this.
ARG NIX_INSTALLER_VERSION=2.35.4
ARG TARGETARCH
RUN set -o pipefail \
 && apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && case "$TARGETARCH" in \
      amd64) triple=x86_64-linux ;; \
      arm64) triple=aarch64-linux ;; \
      *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;; \
    esac \
 && base="https://github.com/NixOS/nix-installer/releases/download/${NIX_INSTALLER_VERSION}" \
 && curl -fsSL "$base/nix-installer-$triple" -o "/tmp/nix-installer-$triple" \
 && curl -fsSL "$base/SHA256SUMS" -o /tmp/SHA256SUMS \
 && grep "nix-installer-$triple\$" /tmp/SHA256SUMS | (cd /tmp && sha256sum -c -) \
 && chmod +x "/tmp/nix-installer-$triple" \
 && "/tmp/nix-installer-$triple" install linux --init none --no-confirm \
 && rm -f "/tmp/nix-installer-$triple" /tmp/SHA256SUMS

# Convert the root-owned daemonless layout into an agent-owned single-user
# store: no build users (none exist at runtime), with nix's unprivileged
# user-namespace build sandbox enabled. sandbox = false is not viable here:
# unsandboxed builds abort on the first tool that creates the hardcoded
# /homeless-shelter HOME, which the fish-completion derivations do. This
# /etc/nix/nix.conf is the single source of truth the overlay carries.
RUN printf '%s\n' \
      'build-users-group =' \
      'sandbox = true' \
      'experimental-features = nix-command flakes' \
      > /etc/nix/nix.conf \
 && chown -R 1000:1000 /nix \
 && test -x /nix/var/nix/profiles/default/bin/nix

# Overlay only: these files land on top of the built-in opencode
# workload, which keeps the platform floor and the agent. Copy only the
# nix store, its configuration, and the volatile opencode.json --
# everything else in the agent's home (fish, starship, tools, cli.json,
# agents/) is written by the Home Manager activation the lifecycle hook
# runs at sandbox creation. Never copy /etc at large from the build
# stage, which would clobber the workload's users; only the
# /etc/nix/nix.conf travels. opencode.json is baked root-owned and the
# workload's startup hook deep-merges the MCP gateway entry into it
# through the agent-owned directory.
FROM scratch
COPY --from=nix /nix /nix
COPY --from=nix /etc/nix/nix.conf /etc/nix/nix.conf
COPY opencode.json /home/agent/.config/opencode/opencode.json
ENV \
    NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    PATH="/home/agent/.nix-profile/bin:/nix/var/nix/profiles/default/bin:/home/agent/.local/bin:/usr/local/share/npm-global/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
