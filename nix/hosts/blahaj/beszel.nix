{
  age.secrets.beszel-agent.file = ../../../secrets/blahaj-beszel-agent.age;

  virtualisation.oci-containers.containers.beszel-hub = {
    image = "henrygd/beszel:0.21.2";
    ports = [
      "127.0.0.1:8090:8090/tcp"
    ];
    volumes = [
      "/var/lib/beszel/data:/beszel_data"
    ];
    environment = {
      APP_URL = "https://monitor.megaparsec.ca";
    };
  };

  systemd.tmpfiles.rules = [ "d /var/lib/beszel/data 0755 root root -" ];
}
