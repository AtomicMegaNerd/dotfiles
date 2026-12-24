{
  config,
  pkgs,
  ...
}:
let
  rcd_pub_key = builtins.readFile ../../../static/certs/rcd_pub_key;

  wan = "eno1";
in
{
  imports = [
    ./hardware-configuration.nix
    ./disk.nix
    ../../nix-common.nix

    # The following are services that we deploy on this host
    ../../blocky.nix
    ../../beszel-agent.nix
  ];

  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  networking = {
    hostName = "blavingad";
    useDHCP = false;
  };

  # Address comes from DHCP, but DNS comes only from config (Blocky) — never
  # from the lease, since the gateway's DHCP DNS points at the hosts running
  # Blocky.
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

  age.secrets.rcd-password.file = ../../../secrets/rcd-password.age;
  # TODO: point at blavingad-beszel-agent.age once it exists
  age.secrets.beszel-agent.file = ../../../secrets/blavingad-beszel-agent.age;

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

  security.pki.certificateFiles = [
    ../../../static/certs/rcd-rootCA-pub.pem
  ];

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

  virtualisation = {
    containers.enable = true;
    # Blocky publishes port 53, so Aardvark DNS listens on another port
    containers.containersConf.settings.network.dns_bind_port = 5353;
    podman = {
      enable = true;
      dockerCompat = true;
      dockerSocket.enable = true;
      defaultNetwork.settings.dns_enabled = true;
    };
    oci-containers.backend = "podman";
  };

  # Containers must reach Aardvark DNS on the host
  networking.firewall.interfaces.podman0 = {
    allowedUDPPorts = [ 5353 ];
    allowedTCPPorts = [ 5353 ];
  };

  system.stateVersion = "26.11";
}
