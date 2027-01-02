---
name: amd-hardware-thermal-tuning
description: >-
  Tunes and diagnoses AMD Ryzen 5 5625U CPU scaling, ryzenadj SMU wattage and
  temperature limits, power-profiles-daemon, Radeon Vega 7 (gfx90c) Vulkan and
  10 GiB GTT memory pool, Realtek RTL8822CE Wi-Fi stability, battery health, and
  stable sysfs hwmon sensor paths on hp255g9. Use this skill for thermal, fan,
  battery, GPU/GTT, Wi-Fi, or kernel parameter tasks.
---

# AMD Hardware, Vulkan & Thermal Tuning (`hp255g9`)

Hardware baseline: **AMD Ryzen 5 5625U** (Barcelo / Zen 3, 6C/12T, 15 W chassis), **Radeon Vega 7 (`1002:15e7`, `gfx90c`, 512 MiB BIOS UMA)**, **16 GB dual-channel DDR4-3200**, **Realtek `RTL8822CE` Wi-Fi**, **BAT1 at 72.3% health**. See [context/HARDWARE_PROFILE.md](../../../context/HARDWARE_PROFILE.md).

## Non-Negotiable Hardware Invariants

1. **NEVER enable `services.thermald`:** It is Intel-only and useless on AMD.
2. **NEVER enable `services.tlp` alongside `services.power-profiles-daemon`:** They fight over `amd-pstate-epp` sysfs knobs.
3. **Keep `amd_pstate=active`** in `boot.kernelParams` (`modules/hardware-tuning.nix`).
4. **Keep `ryzenadj-limits.service` + 3-minute timer:** `amd-pstate-epp` only sends hints; the HP EC can reset limits on AC/resume events. Default physical cap: `18 W STAPM / 22 W fast / 20 W slow / 82 °C Tctl`.
5. **Keep 10 GiB dynamic GTT (`ttm.pages_limit=2621440` and `ttm.page_pool_size=2621440`):** Never switch back to deprecated `amdgpu.gttsize`, and do **not** raise above ~10–11 GiB on 16 GB RAM (or desktop/OS will OOM during 8B+ inference).
6. **Use Vulkan (`RADV`), NOT ROCm:** `gfx90c` is unsupported by official ROCm. Keep `hardware.graphics` (not deprecated `hardware.opengl`) and `amdgpu.gpu_recovery=1` in `boot.kernelParams` so a hung Vulkan compute ring resets instead of hard-locking the desktop.
7. **Realtek `RTL8822CE` Wi-Fi fix:** Keep `options rtw88_pci disable_aspm=y disable_msi=y`, `options rtw88_core disable_lps_deep=y`, and `networking.networkmanager.wifi.powersave = false`. Changes to `rtw88_pci` require a **full power-off cold boot**, not a soft reboot.

## Built-in Helper Commands

- `sys-health` — Full snapshot: CPU/GPU/NVMe temps, fan, RAM, ZRAM, VRAM/GTT pool, power profile, `amd_pstate` EPP, storage, `llama-swap`, `earlyoom`, and currently loaded model.
- `power-cool` — Silent/cool (`12 W STAPM / 15 W boost / 75 °C` + `power-saver`).
- `power-work` — Daily default (`18 W STAPM / 22 W boost / 82 °C` + `balanced`).
- `power-boost` — Burst compile/LLM (`25 W STAPM / 28 W boost / 88 °C` + `performance`).
- `amdgpu_top` — Live Vega 7 GPU utilization, clocks, VRAM, and GTT monitor.

## Diagnostics Commands

```bash
# Quick health check
sys-health

# Verify kernel params & driver
cat /proc/cmdline
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver
cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference

# Verify ryzenadj service & timer
systemctl status ryzenadj-limits.service ryzenadj-limits.timer --no-pager

# Verify Mesa RADV Vulkan device
vulkaninfo --summary

# Verify battery health & power draw
upower -i /org/freedesktop/UPower/devices/battery_BAT1

# Verify Wi-Fi stability & power-save off
iw dev
nmcli -f GENERAL,WIFI-PROPERTIES device show
```

## Stable Sysfs Sensor Paths (Never Use `hwmonN` Indices)

| Sensor | Stable PCI / Platform Path | Input File |
| :--- | :--- | :--- |
| CPU (`k10temp`) | `/sys/devices/pci0000:00/0000:00:18.3/hwmon` | `temp1_input` |
| NVMe (`nvme0`) | `/sys/devices/pci0000:00/0000:00:02.3/0000:03:00.0/nvme/nvme0` | `temp2_input` *(no `/hwmon` subdir)* |
| iGPU (`amdgpu`) | `/sys/devices/pci0000:00/0000:00:08.1/0000:04:00.0/hwmon` | `temp1_input` |
| HP Fan (`hp-wmi`) | `/sys/devices/platform/hp-wmi` | `fan1_input`, `fan2_input` |

## Future 32 GB RAM Upgrade Recipe (2×16 GB DDR4-3200)

- Update `ttm.pages_limit` and `ttm.page_pool_size` in `modules/hardware-tuning.nix` to `5767168` (`22 GiB` = `22 * 262144`) or `6291456` (`24 GiB`).
- Raise `boot.tmp.tmpfsSize` in `modules/ssd-defense.nix` to `"8G"`.
