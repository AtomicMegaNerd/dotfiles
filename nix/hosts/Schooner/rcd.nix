{ pkgs, ... }:
{
  imports = [
    ../../hm_base.nix
    ../../agent-skills.nix
    ../../rift.nix
    ../../rex.nix
  ];

  home = {
    packages = with pkgs; [
      docker-compose
      docker-sbx
      gh
      mkcert
      nss.tools
      skills
      skopeo
    ];

    username = "rcd";
    homeDirectory = "/Users/rcd";
    stateVersion = "24.11";
    file.".ssh/config".source = ../../../static/hosts/Schooner/ssh_config;
    file.".ssh/allowed_signers".source = ../../../static/certs/rcd_pub_key;
    file.".sbxenv.yaml".source = ../../../static/hosts/Schooner/sbx/sbxenv.yaml;
  };
}
