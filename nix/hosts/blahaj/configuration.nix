{
  config,
  pkgs,
  ...
}:
let
  rcd_pub_key = builtins.readFile ../../../static/certs/rcd_pub_key;
  inherit (import ./blahaj-network.nix) microVmNet podmanNetwork;

  wan = "enp0s31f6";

  # Blocky publishes port 53, so Aardvark DNS listens on another port
  aardvarkPort = 5353;

in
{
  imports = [
    ./hardware-configuration.nix
    ../../nix-common.nix

    # The following are services that we deploy on this host
    ./blocky.nix
    ./freshrss.nix
    ./actualbudget.nix
    ./beszel.nix
    ./starfeed.nix
    ./cloudflare-ddns.nix
    ./caddy.nix
    ./forgejo.nix
    ./backup.nix
  ];

  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    kernelModules = [ "vhost_net" ];
    loader = {
      systemd-boot = {
        enable = true;
        bootCounting.enable = true;
      };
      efi.canTouchEfiVariables = true;
    };
  };

  networking = {
    hostName = "blahaj";
    useDHCP = false;
    nat = {
      enable = true;
      enableIPv6 = true;
      externalInterface = wan;
      internalInterfaces = [ microVmNet.bridge ];
    };
    # Containers must reach Aardvark DNS on the host
    firewall.interfaces.podman0 = {
      allowedUDPPorts = [ aardvarkPort ];
      allowedTCPPorts = [ aardvarkPort ];
    };
    # We want to hardcode DNS servers because DHCP from our gateway uses THIS machine running
    # Blocky for DNS. This is the one machine on the network that does not.
    nameservers = [
      "9.9.9.9"
      "149.112.112.112"
      "2620:fe::fe"
      "2620:fe::9"
    ];
  };

  systemd.network = {
    enable = true;
    networks = {
      "10-wan" = {
        matchConfig.Name = wan;
        networkConfig = {
          DHCP = "ipv4";
          IPv6AcceptRA = true;
        };
        dhcpV4Config.UseDNS = false;
        ipv6AcceptRAConfig.UseDNS = false;
        linkConfig.RequiredForOnline = "routable";
      };

      "20-${microVmNet.bridge}" = {
        matchConfig.Name = microVmNet.bridge;
        address = [
          microVmNet.v4.hostCidr
          microVmNet.v6.hostCidr
        ];
        networkConfig = {
          ConfigureWithoutCarrier = true;
          IPv4Forwarding = true;
          IPv6Forwarding = true;
        };
        # The bridge has no carrier until a VM attaches
        linkConfig.RequiredForOnline = "no";
      };

      "21-microvm-taps" = {
        matchConfig.Name = "${microVmNet.tapPrefix}*";
        networkConfig.Bridge = microVmNet.bridge;
      };
    };

    netdevs."20-${microVmNet.bridge}".netdevConfig = {
      Kind = "bridge";
      Name = microVmNet.bridge;
    };
  };

  time.timeZone = "America/Edmonton";
  i18n.defaultLocale = "en_CA.UTF-8";

  age.secrets.rcd-password.file = ../../../secrets/rcd-password.age;

  users.users.rcd = {
    isNormalUser = true;
    description = "Chris Dunphy";
    extraGroups = [
      "wheel"
      "podman"
    ];
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [ rcd_pub_key ];
    linger = true;
    hashedPasswordFile = config.age.secrets.rcd-password.path;
  };

  # Root is locked; access is rcd + sudo only.
  users.users.root.hashedPassword = "!";

  programs = {
    fish.enable = true;
    nix-ld.enable = true; # Allow running unpatched Linux binaries
    neovim.enable = true;
    starship.enable = true;
    git.enable = true;
  };

  environment.systemPackages = with pkgs; [
    dig
    rsync
  ];

  virtualisation = {
    containers.enable = true;
    containers.containersConf.settings.network.dns_bind_port = aardvarkPort;
    podman = {
      enable = true;
      dockerCompat = true;
      dockerSocket.enable = true;
      defaultNetwork.settings = podmanNetwork // {
        dns_enabled = true;
      };
    };
    oci-containers.backend = "podman";
  };

  services = {
    openssh = {
      enable = true;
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
      enable = true; # defaults to all btrfs mounts: / and /data
      interval = "monthly";
    };

    userborn.enable = true;
  };

  # Nix Config
  nix = {
    package = pkgs.nixVersions.stable;
    buildLogRetention = "30d";
  };

  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 7d --keep 3";
    };
  };

  security.pki.certificateFiles = [
    ../../../static/certs/rcd-rootCA-pub.pem
  ];

  system.stateVersion = "23.11";
}
