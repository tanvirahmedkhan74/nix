# SSD endurance & write-amplification defense for:
# GIGABYTE GP-GSM2NE3256GNTD (256 GB, Phison PS5013-E13 DRAM-less, 300 TBW, 12% used)
{ config, pkgs, lib, ... }:

{
  # 1. Pure compressed ZRAM swap in RAM — eliminates disk swapfile writes completely
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 75; # ~10.8 GiB compressed swap headroom on 14.4 GiB OS RAM
  };

  # 2. Ephemeral /tmp in RAM — absorbs LaTeX aux files, compilers, and coding agent scratch writes
  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "4G"; # Capped so runaway builds cannot starve 16 GB RAM
  };

  # 3. Journald in RAM — eliminates continuous small log writes to DRAM-less NAND
  # (If you ever want crash logs across reboots, swap Storage = "volatile" -> "persistent"
  #  and uncomment SystemMaxUse + SyncIntervalSec below.)
  services.journald.settings.Journal = {
    Storage = "volatile";
    RuntimeMaxUse = "64M";
    # Storage = "persistent";
    # SystemMaxUse = "64M";
    # SyncIntervalSec = "10m";
  };

  # 4. Profile-Sync-Daemon — runs browser SQLite/cache profiles in tmpfs & syncs cleanly every 30 min
  # (30min interval chosen for safety given the laptop's historical unsafe-shutdown count)
  services.psd = {
    enable = true;
    resyncTimer = "30min";
  };

  # 5. ZRAM-optimal VM tuning + balanced crash-safe write coalescing (10s / 20s) + safe SysRq
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;          # Recommended for ZRAM-only (no disk swap)
    "vm.page-cluster" = 0;          # Disable swap readahead (optimal for ZRAM)
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.dirty_writeback_centisecs" = 1000; # 10s batch flush to reduce random 4K NAND churn
    "vm.dirty_expire_centisecs" = 2000;    # 20s max dirty age (safe against abrupt power loss)
    "kernel.sysrq" = 244;           # Safe Alt+SysRq+REISUB recovery (unraw/sync/ro/kill/reboot)
  };

  # 5b. Freeze prevention: replace unconfigured systemd-oomd with earlyoom (~2 MB RAM)
  # Acts BEFORE ZRAM thrashing locks up Niri; kills runaway llama-server first & keeps desktop alive
  systemd.oomd.enable = false;
  services.earlyoom = {
    enable = true;
    enableNotifications = true;
    freeMemThreshold = 8;       # SIGTERM below 8% free RAM (~1.15 GiB)...
    freeSwapThreshold = 15;     # ...and below 15% free ZRAM
    freeMemKillThreshold = 4;   # SIGKILL below 4% free RAM (~590 MiB)...
    freeSwapKillThreshold = 10; # ...and below 10% free ZRAM
    extraArgs = [
      "--prefer" "^(llama-server)$"
      "--avoid" "^(systemd|systemd-journal|systemd-logind|niri|waybar|mako|hyprlock|swaylock|greetd|kitty|zellij|zsh|sshd|NetworkManager|pipewire|wireplumber|dbus-daemon|llama-swap)$"
    ];
  };

  # 6. Btrfs NOCOW (+C) on /var/lib/llama-swap/models is configured alongside
  #    the static llama-swap user in modules/ai-local.nix so ownership never clashes.

  # 7. Periodic fstrim backup alongside Btrfs discard=async (passes through LUKS2 allowDiscards)
  services.fstrim = {
    enable = true;
    interval = "weekly";
  };

  # Skip bulky /share/doc HTML outputs (saves SSD space & avoids broken upstream python3.14-doc Sphinx build)
  documentation.doc.enable = false;

  # 8. Keep /nix/store compact, binary-cache-first, and thermally capped during rebuilds
  nix = {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      auto-optimise-store = true;  # Hard-link deduplication
      warn-dirty = false;
      cores = 4;                   # Avoid 12-thread thermal spike if anything ever builds locally
      max-jobs = 2;
      trusted-users = [ "root" "@wheel" ];
      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };
  };
}
