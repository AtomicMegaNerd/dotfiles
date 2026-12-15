# Nix settings shared by the NixOS and nix-darwin hosts. Garbage collection differs per
# platform so it lives in the host configs.
{
  # Unfree packages are allowed everywhere since the single nixpkgs input provides all of
  # our development tooling.
  nixpkgs.config.allowUnfree = true;

  nix = {
    channel.enable = false;
    settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
  };
}
