{ config, pkgs, lib, userConfig, ... }:

{
  imports = [
    ../../modules/hardware-tuning.nix
    ../../modules/ssd-defense.nix
    ../../modules/desktop-niri.nix
    ../../modules/boot-and-login.nix
    ../../modules/ai-local.nix
    ../../modules/academic-dev.nix
  ];

  # ---------------------------------------------------------------------------
  # BOOTLOADER (GRUB 2 UEFI with macOS Sequoia Dark Glass 1080p theme)
  # Configured in modules/boot-and-login.nix (replaces plain text systemd-boot).
  # ---------------------------------------------------------------------------
  boot.loader.efi.canTouchEfiVariables = true;

  # ---------------------------------------------------------------------------
  # NETWORKING, LOCALE & TIME
  # ---------------------------------------------------------------------------
  networking = {
    hostName = userConfig.hostname;
    networkmanager = {
      enable = true;
      wifi.powersave = false; # Prevents Realtek RTL8822CE drops/latency spikes
    };
    firewall = {
      enable = true;
      # Keep local LLM proxy (8080) strictly loopback-only
    };
  };

  time.timeZone = userConfig.timeZone;
  i18n.defaultLocale = userConfig.locale;
  console.keyMap = "us";

  # ---------------------------------------------------------------------------
  # USER ACCOUNT
  # ---------------------------------------------------------------------------
  programs.zsh.enable = true;

  users.users.${userConfig.username} = {
    isNormalUser = true;
    description = userConfig.fullName;
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "render"
      "audio"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKDi+bMEUUy1WXzwXGn3xyCoC8MkIVAivMTmgeqTYoDn tanvirahmedkhan74@gmail.com"
    ];
  };

  # Allow unfree firmware/apps if needed (e.g. Obsidian, Zoom, or unfree CLI agents)
  nixpkgs.config.allowUnfree = true;

  # Require password for sudo and show `*` feedback for each entered character
  security.sudo = {
    wheelNeedsPassword = true;
    extraConfig = ''
      Defaults pwfeedback
    '';
  };

  # Clean SSH client/agent support for GitHub / Overleaf / cluster compute
  # (Disable GNOME's gcr-ssh-agent so it does not conflict with OpenSSH ssh-agent)
  programs.ssh.startAgent = true;
  services.gnome.gcr-ssh-agent.enable = false;

  # OpenSSH server (LAN remote access & management)
  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = true;
    };
  };

  # Firmware updates via fwupd (HP BIOS / NVMe updates when available)
  services.fwupd.enable = true;

  # NixOS 26.11 state version — do not change after initial install
  system.stateVersion = "26.11";
}
