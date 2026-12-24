{
  imports = [
    ./hardware-configuration.nix
    (import ../../home-server.nix {
      wan = "enp0s31f6";
      stateVersion = "23.11";
    })
    ../../nix-common.nix

    # The following are services that we deploy on this host
    ../../blocky.nix
    ../../podman.nix
    ./freshrss.nix
    ./actualbudget.nix
    ./beszel.nix
    ../../beszel-agent.nix
    ./starfeed.nix
    ./cloudflare-ddns.nix
    ./caddy.nix
    ./backup.nix
  ];

  networking.hostName = "blahaj";
}
