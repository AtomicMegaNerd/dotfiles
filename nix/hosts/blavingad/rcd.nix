{
  imports = [
    ../../hm_base.nix
  ];

  home = {
    username = "rcd";
    homeDirectory = "/home/rcd";
    stateVersion = "26.11";
  };

  programs.ssh.enable = true;
  programs.ssh.enableDefaultConfig = false;

  services.rex.enable = true;
}
