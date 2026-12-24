{
  networking.firewall.interfaces.podman0 = {
    allowedUDPPorts = [ 5353 ];
    allowedTCPPorts = [ 5353 ];
  };

  virtualisation = {
    containers = {
      enable = true;
      registries.settings.unqualified-search-registries = [ "docker.io" ];
      # DNS on the host already uses port 53
      containersConf.settings.network.dns_bind_port = 5353;
    };

    podman = {
      enable = true;
      dockerCompat = true;
      dockerSocket.enable = true;
      defaultNetwork.settings = {
        dns_enabled = true;
        ipv6_enabled = true;
        subnets = [
          {
            subnet = "10.88.0.0/16";
            gateway = "10.88.0.1";
          }
          {
            subnet = "fd00::/64";
            gateway = "fd00::1";
          }
        ];
      };
    };

    oci-containers.backend = "podman";
  };
}
