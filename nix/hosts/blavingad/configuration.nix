{
  config,
  pkgs,
  ...
}:
let
  rcd_pub_key = builtins.readFile ../../../static/certs/rcd_pub_key;
in
{
  imports = [
    ./hardware-configuration.nix
    ./disk.nix
    ../../nix-common.nix
  ];

  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  networking.hostName = "blavingad";

  time.timeZone = "America/Edmonton";
  i18n.defaultLocale = "en_CA.UTF-8";

  age.secrets.rcd-password.file = ../../../secrets/rcd-password.age;

  users.users.rcd = {
    isNormalUser = true;
    description = "Chris Dunphy";
    extraGroups = [ "wheel" ];
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [ rcd_pub_key ];
    hashedPasswordFile = config.age.secrets.rcd-password.path;
    linger = true;
  };

  # Root is locked; access is rcd + sudo only.
  users.users.root.hashedPassword = "!";

  programs = {
    fish.enable = true;
    git.enable = true;

    nix-ld.enable = true; # Allow running unpatched Linux binaries

    nh = {
      enable = true;
      clean = {
        enable = true;
        dates = "weekly";
        extraArgs = "--keep-since 7d --keep 3";
      };
    };
  };

  services = {
    openssh = {
      enable = true;
      # Pin the host key to the ed25519 pair generated in 1Password and
      # delivered at provision time — it is also the agenix identity.
      hostKeys = [
        {
          path = "/etc/ssh/ssh_host_ed25519_key";
          type = "ed25519";
        }
      ];
      settings = {
        PasswordAuthentication = false;
        PermitRootLogin = "no";
        KbdInteractiveAuthentication = false;
        AllowUsers = [ "rcd" ];
        LoginGraceTime = "30s";
        MaxAuthTries = "3";
        X11Forwarding = false;
      };
    };

    btrfs.autoScrub = {
      enable = true;
      interval = "monthly";
    };

    userborn.enable = true;
  };

  # Nix Config
  nix.package = pkgs.nixVersions.stable;

  system.stateVersion = "26.11";
}
