---
name: linux-storage-btrfs-ssd
description: >-
  Manages Disko partitioning, LUKS2 encryption with TRIM pass-through, Btrfs
  subvolumes and compression, per-directory NOCOW (+C), ZRAM/tmpfs/sysctl
  write-amplification tuning, psd, and NVMe SMART endurance audits on hp255g9.
  Use this skill for disk layout, storage usage, swap, mount options, fstrim,
  or SSD health tasks.
---

# Linux Storage, Btrfs & SSD Endurance (`hp255g9`)

Target drive: **GIGABYTE `GP-GSM2NE3256GNTD` (256 GB / 238.5 GiB, Phison PS5013-E13 DRAM-less PCIe 3.0 x4, 300 TBW)**. Baseline before NixOS install: `12%` used, `27.46 TB` written, **`479` historical unsafe shutdowns**. See [context/HARDWARE_PROFILE.md](../../../context/HARDWARE_PROFILE.md).

## Non-Negotiable Storage Invariants

1. **No disk swapfile or swap partition:** Keep pure compressed `zramSwap` (`zstd`, `memoryPercent = 75`) paired with `vm.swappiness = 180` and `vm.page-cluster = 0` in `modules/ssd-defense.nix`.
2. **Never add `"nodatacow"` to `hosts/hp255g9/disko.nix` Btrfs `mountOptions`:** On Linux Btrfs, `nodatacow` is filesystem-wide and silently disables `compress=zstd:1` on `/`, `/nix`, and `/home`. Keep `compress=zstd:1,noatime,space_cache=v2,discard=async` on all subvolumes.
3. **Per-directory NOCOW (`+C`) only for multi-GB GGUF weights:** Applied exclusively to `/var/lib/llama-swap/models` via `systemd.tmpfiles.rules` (`"h /var/lib/llama-swap/models - - - - +C"`). Verify with `lsattr -d /var/lib/llama-swap/models`.
4. **Keep LUKS2 `allowDiscards = true`:** Required so `discard=async` and weekly `fstrim` pass TRIM through `cryptroot` to protect the Phison E13 SLC cache.
5. **Keep crash-safe moderate writeback + safe SysRq + OOM killer:** Because of historical unsafe shutdowns, keep `vm.dirty_writeback_centisecs = 1000` (10 s) / `vm.dirty_expire_centisecs = 2000` (20 s), `kernel.sysrq = 244` (safe `Alt+SysRq+REISUB` recovery), `systemd.oomd.enable = false` + `services.earlyoom`, and `services.psd.resyncTimer = "30min"` — never stretch writeback to 60 s+.
6. **Keep ephemeral churn on `tmpfs`:** `/tmp` stays `tmpfs` capped at `4G`, `journald` stays volatile (`64M`), `CCACHE_DIR = "/tmp/ccache"`, `~/.latexmkrc` routes aux files to `/tmp/latexmk-aux`, and Zellij keeps `session_serialization = false`.
7. **Keep disk usage under 75% (~60 GiB free):** Never install `texliveFull` (~7 GB) or Docker Overleaf CE (~10–15 GB). Keep `systemd-boot.configurationLimit = 5`, `auto-optimise-store = true`, and weekly GC (`--delete-older-than 7d`). Audit usage with `baobab`, `ncdu`, `compsize` (real Btrfs `zstd:1` compression), or `gnome-disks`.

## Routine Inspection Commands

```bash
# SMART endurance, writes, controller temp, unsafe shutdowns
ssd-health
sudo nvme smart-log /dev/nvme0

# Btrfs space allocation, compression & subvolumes
sudo btrfs filesystem usage /
sudo btrfs subvolume list /
mount | grep btrfs

# Verify NOCOW (+C) ONLY on models dir (note: +C only affects newly created files!)
lsattr -d /var/lib/llama-swap/models

# ZRAM & tmpfs check
zramctl
free -h
df -h / /home /nix /tmp /var/lib/llama-swap

# Verify TRIM pass-through through LUKS2
lsblk --discard
systemctl status fstrim.timer
```

## Safe Storage Remediation

- **High `/nix/store` usage:** Run `clean-nix` (`sudo nix-collect-garbage --delete-older-than 7d && nix store optimise`).
- **Large unused LLM weights:** Remove old `.gguf` files under `/var/lib/llama-swap/models` (they re-download cleanly via `-hf` on demand).
- **Existing files inside a newly `+C` directory:** Btrfs `+C` only applies to *new* zero-length files; rewrite/copy-replace a file if it was created before `+C` was set.
- **Disko warning:** Never run `disko` destroy/format against the live root drive! Changes to `hosts/hp255g9/disko.nix` apply only on reinstall unless mirrored carefully in live mount/hardware config.
- **Future 1 TB DRAM-cached NVMe upgrade:** Update `device` in `hosts/hp255g9/disko.nix` if changed; can relax `configurationLimit` to `10`.
