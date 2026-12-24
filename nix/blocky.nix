{
  lib,
  pkgs,
  ...
}:
let
  blockyVersion = "v0.39.0";
  domain = "megaparsec.ca";
  upstreams = [
    "9.9.9.9"
    "149.112.112.112"
    "2620:fe::fe"
    "2620:fe::9"
  ];
  blahaj = "192.168.1.232,2604:3d09:676:2d40:6e4b:90ff:fe4f:bed4";

  hosts = {
    inherit blahaj;
    blavingad = "192.168.1.35,2604:3d09:676:2d40:9afa:9bff:fe12:a80e";
    schooner = "192.168.1.238,2604:3d09:676:2d40:85b:b73e:966d:2c53";
    gateway = "192.168.1.1,2604:3d09:676:2d40::1";
    freshrss = blahaj;
    monitor = blahaj;
    budget = blahaj;
  };

  # Every host resolves against Blocky on the two servers.
  nameservers = lib.flatten (
    map (lib.splitString ",") [
      hosts.blahaj
      hosts.blavingad
    ]
  );

  settings = {
    ports.dns = 53;
    upstreams.groups.default = upstreams;
    # Each short name and its FQDN get the same addresses.
    customDNS.mapping = lib.concatMapAttrs (name: addresses: {
      ${name} = addresses;
      "${name}.${domain}" = addresses;
    }) hosts;
    blocking = {
      denylists.ads = [ "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts" ];
      clientGroupsBlock.default = [ "ads" ];
    };
  };
in
{
  # Every host resolves through Blocky. Upstreams are hardcoded above, so this
  # is not a loop: Blocky never queries itself.
  networking.nameservers = nameservers;

  # resolved would conflict with Blocky's listener on port 53.
  services.resolved.enable = false;

  virtualisation.oci-containers.containers.blocky = {
    image = "docker.io/spx01/blocky:${blockyVersion}";
    ports = map (protocol: "53:53/${protocol}") [
      "tcp"
      "udp"
    ];
    volumes = [ "${(pkgs.formats.yaml { }).generate "blocky.yml" settings}:/app/config.yml:ro" ];
  };
}
