{
  inputs,
  pkgs,
  lib,
  config,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./persist.nix
    ./packages.nix
    ./sops.nix
  ];

  # This will add each flake input as a registry
  # To make nix3 commands consistent with your flake
  nix.registry = (lib.mapAttrs (_: flake: { inherit flake; })) (
    (lib.filterAttrs (_: lib.isType "flake")) inputs
  );

  # This will additionally add your inputs to the system's legacy channels
  # Making legacy nix commands consistent as well, awesome!
  nix.nixPath = [ "/etc/nix/path" ];

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [ "python3.14-ecdsa-0.19.2" ];

  environment = {
    variables = {
      EDITOR = "nvim";
      BROWSER = "firefox";
      DEFAULT_BROWSER = "firefox";
      TERMINAL = "kitty";
      HYPRSHOT_DIR = "/home/gromit/screenshots/";
    };
    etc = lib.mapAttrs' (name: value: {
      name = "nix/path/${name}";
      value.source = value.flake;
    }) config.nix.registry;
  };

  nix.gc.automatic = true;
  nix.settings = {
    experimental-features = [ "nix-command flakes" ];
    auto-optimise-store = true;
  };

  networking = {
    # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
    # (the default) this is the recommended approach. When using systemd-networkd it's
    # still possible to use this option, but it's recommended to use it in conjunction
    # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
    # networking.interfaces.wlp4s0.useDHCP = lib.mkDefault true;
    useDHCP = lib.mkDefault true;
    hostName = "wumbo";
    #  wireless = {
    #    enable = true;
    # #networks = inputs.piss.networks;
    # #userControlled.enable = true;
    #  };
    networkmanager.enable = true;
    firewall.extraCommands = ''
      iptables -I INPUT -m pkttype --pkt-type multicast -j ACCEPT
      iptables -A INPUT -m pkttype --pkt-type multicast -j ACCEPT
      iptables -I INPUT -p udp -m udp --match multiport --dports 1990,2021 -j ACCEPT
    '';
  };

  time.timeZone = "America/Los_Angeles";
  time.hardwareClockInLocalTime = true;

  hardware = {
    bluetooth.enable = true;
    #pulseaudio.enable = true;
  };

  users.mutableUsers = false;

  users.users = {
    root.initialHashedPassword = config.sops.secrets.tanjoubi.path; # config.sops.placeholder.tanjoubi;
    gromit = {
      initialHashedPassword = config.sops.secrets.tanjoubi.path; # config.sops.placeholder.tanjoubi;
      extraGroups = [
        "wheel"
        "docker"
        "networkmanager"
        "dialout"
      ];
      isNormalUser = true;
      shell = pkgs.zsh;
    };
  };

  programs = {
    zsh = {
      enable = true;
    };
    hyprland = {
      enable = true;
      withUWSM = true;
      xwayland.enable = true;
      portalPackage = pkgs.xdg-desktop-portal-hyprland;
    };
  };

  # Enables copy / paste when running in a KVM with spice.
  services = {
    displayManager = {
      gdm.enable = true;
      defaultSession = "hyprland";
    };

    tailscale.enable = true;
    spice-vdagentd.enable = true;

    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };

    printing = {
      enable = true;
      drivers = [ pkgs.brlaser ];
    };

    xserver = {
      enable = true;
      videoDrivers = [ "amdgpu" ];
    };
  };
  systemd.services.restart-nm = {
    wantedBy = [ "suspend.target" ];
    partOf = [ "suspend.target" ];
    #script = "${pkgs.systemd}/bin/systemctl start NetworkManager";
  };

  virtualisation.docker.enable = true;

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  system.stateVersion = "24.05";
}
