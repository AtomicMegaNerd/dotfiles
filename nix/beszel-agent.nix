{
  config,
  ...
}:
{
  virtualisation.oci-containers.containers.beszel-agent = {
    image = "henrygd/beszel-agent:0.21.2";
    volumes = [
      "/var/lib/beszel/agent:/var/lib/beszel-agent"
      "/run/podman/podman.sock:/run/podman/podman.sock:ro"
      "/run/dbus/system_bus_socket:/run/dbus/system_bus_socket:ro"
      "${../static/certs/rcd-rootCA-pub.pem}:/certs/rcd-rootCA-pub.pem:ro"
    ];
    environment = {
      DOCKER_HOST = "unix:///run/podman/podman.sock";
      HUB_URL = "https://monitor.megaparsec.ca";
      SERVICE_PATTERNS = "podman-*";
      SSL_CERT_FILE = "/certs/rcd-rootCA-pub.pem";
    };
    environmentFiles = [ config.age.secrets.beszel-agent.path ];
    extraOptions = [ "--network=host" ];
  };

  systemd.tmpfiles.rules = [ "d /var/lib/beszel/agent 0755 root root -" ];
}
