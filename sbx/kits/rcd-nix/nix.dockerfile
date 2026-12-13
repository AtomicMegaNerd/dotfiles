# syntax=docker/dockerfile:1
FROM debian:trixie-slim AS nix
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG TARGETARCH
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp
RUN case "$TARGETARCH" in \
      amd64) triple=x86_64-linux ;; \
      arm64) triple=aarch64-linux ;; \
      *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;; \
    esac \
 && base="https://github.com/NixOS/nix-installer/releases/latest/download" \
 && curl -fsSL "$base/nix-installer-$triple" -o "nix-installer-$triple" \
 && curl -fsSL "$base/SHA256SUMS" -o SHA256SUMS \
 && grep "nix-installer-$triple\$" SHA256SUMS | sha256sum -c - \
 && chmod +x "nix-installer-$triple" \
 && ./"nix-installer-$triple" install linux --init none --no-confirm \
 && chown -R 1000:1000 /nix \
 && test -x /nix/var/nix/profiles/default/bin/nix

FROM scratch
COPY --from=nix /nix /nix
COPY nix.conf /etc/nix/nix.conf
COPY flake.nix flake.lock /opt/sbx-nix/
COPY --chown=1000:1000 static/sandbox.fish /home/agent/.config/fish/conf.d/sandbox.fish
ENV NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    PATH="/home/agent/.nix-profile/bin:/nix/var/nix/profiles/default/bin"
