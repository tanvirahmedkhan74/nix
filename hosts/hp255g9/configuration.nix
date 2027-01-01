{ config, pkgs, lib, userConfig, ... }:

{
  imports = [
    ../../modules/hardware-tuning.nix
    ../../modules/ssd-defense.nix
    ../../modules/desktop-niri.nix
    ../../modules/ai-local.nix
    ../../modules/academic-dev.nix
  ];

  # ---------------------------------------------------------------------------
  # BOOTLOADER (UEFI systemd-boot + fast systemd initrd for LUKS2)
  # ---------------------------------------------------------------------------
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 5; # Keep /boot and /nix/store slim on 256 GB NVMe
      editor = false;         # Security best practice with LUKS2
    };
    efi.canTouchEfiVariables = true;
  };
  boot.initrd.systemd.enable = true;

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
  };

  # Allow unfree firmware/apps if needed (e.g. Obsidian, Zoom, or unfree CLI agents)
  nixpkgs.config.allowUnfree = true;

  # Passwordless sudo only for quick thermal profile switching if desired?
  # Kept standard (password required) for strong security.
  security.sudo.wheelNeedsPassword = true;

  # Clean SSH client/agent support for GitHub / Overleaf / cluster compute
  programs.ssh.startAgent = true;

  # Firmware updates via fwupd (HP BIOS / NVMe updates when available)
  services.fwupd.enable = true;

  # NixOS 26.11 state version — do not change after initial install
  system.stateVersion = "26.11";
}
