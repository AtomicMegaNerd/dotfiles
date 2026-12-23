let
  user = builtins.readFile ../static/certs/rcd_pub_key;
  blahaj = builtins.readFile ../static/hosts/blahaj/blahaj_pub_key;
  blavingad = builtins.readFile ../static/hosts/blavingad/blavingad_pub_key;
in
{
  "starfeed-config.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
  "cloudflare-ddns-token.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
  "internal-tls-cert.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
  "internal-tls-key.age".publicKeys = [
    user
    blahaj
    blavingad
  ];

  "beszel-agent.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
  "forgejo-runner-token.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
  "runner-beszel-agent.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
  "restic-password.age".publicKeys = [
    user
    blahaj
    blavingad
  ];

  "local-container-registry.age".publicKeys = [
    user
    blavingad
  ];

  # This is for the UNIX password
  "rcd-password.age".publicKeys = [
    user
    blahaj
    blavingad
  ];
}
