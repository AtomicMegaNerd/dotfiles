{
  wan,
  stateVersion,
}:
{
  config,
  pkgs,
  ...
}:
let
  rcd_pub_key = builtins.readFile ../static/certs/rcd_pub_key;
in
{
  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    loader = {
      systemd-boot = {
        enable = true;
        bootCounting.enable = true;
      };
      efi.canTouchEfiVariables = true;
    };
  };

  networking.useDHCP = false;

  # IP Address comes from DHCP, but DNS comes from local DNS server
  systemd.network = {
    enable = true;
    networks."10-wan" = {
      matchConfig.Name = wan;
      networkConfig = {
        DHCP = "ipv4";
        IPv6AcceptRA = true;
      };
      dhcpV4Config.UseDNS = false;
      ipv6AcceptRAConfig.UseDNS = false;
      linkConfig.RequiredForOnline = "routable";
    };
  };

  time.timeZone = "America/Edmonton";
  i18n.defaultLocale = "en_CA.UTF-8";

  users.users = {
    rcd = {
      isNormalUser = true;
      description = "Chris Dunphy";
      extraGroups = [
        "wheel"
        "podman"
      ];
      shell = pkgs.fish;
      openssh.authorizedKeys.keys = [ rcd_pub_key ];
      hashedPasswordFile = config.age.secrets.rcd-password.path;
      linger = true;
    };

    # Root is locked; access is rcd + sudo only.
    root.hashedPassword = "!";
  };

  security.pki.certificateFiles = [ ../static/certs/rcd-rootCA-pub.pem ];
  age.secrets.rcd-password.file = ../secrets/rcd-password.age;

  programs = {
    fish.enable = true;
    git.enable = true;
    neovim.enable = true;
    starship.enable = true;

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

  environment.systemPackages = with pkgs; [
    dig
    rsync
  ];

  nix = {
    package = pkgs.nixVersions.stable;
    buildLogRetention = "30d";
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
        # Rex iOS has no EtM MAC support yet.
        Macs = [
          "hmac-sha2-512-etm@openssh.com"
          "hmac-sha2-256-etm@openssh.com"
          "umac-128-etm@openssh.com"
          "hmac-sha2-256"
        ];
      };
    };

    btrfs.autoScrub = {
      enable = true;
      interval = "monthly";
    };

    userborn.enable = true;
  };

  system.stateVersion = stateVersion;
}
