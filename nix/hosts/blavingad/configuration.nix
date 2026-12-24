{
  imports = [
    ./hardware-configuration.nix
    ./disk.nix
    (import ../../home-server.nix {
      wan = "eno1";
      stateVersion = "26.11";
    })
    ../../nix-common.nix

    # The following are services that we deploy on this host
    ../../blocky.nix
    ../../podman.nix
    ../../beszel-agent.nix
  ];

  networking.hostName = "blavingad";

  age.secrets.beszel-agent.file = ../../../secrets/blavingad-beszel-agent.age;
}
