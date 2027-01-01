# Verified Hardware Profile (`hp255g9`)

All values below were measured directly on bare metal (Jan 2027, prior to wiping Ubuntu 26.04.1 LTS for NixOS 26.11).

## Core Specifications
| Subsystem | Exact Hardware | Measured Details & Tuning Target |
| :--- | :--- | :--- |
| **Chassis** | HP 255 15.6 inch G9 Notebook PC | Single-fan/heatpipe 15 W thin laptop; 1920×1080 `eDP-1` + `HDMI-A-1` |
| **CPU** | AMD Ryzen 5 5625U (Barcelo / Zen 3) | 6C / 12T, 15 W nominal, 4.39 GHz boost, 16 MB L3, AVX2/FMA3/AES-NI (no AVX-512), `amd-pstate-epp` (`amd_pstate=active`) |
| **iGPU** | AMD Radeon Vega 7 (`1002:15e7`, `gfx90c`) | Integrated GPU only (no dGPU). 7 CUs up to 1800 MHz. Mesa RADV **Vulkan** backend (ROCm unsupported on `gfx90c`). |
| **RAM** | **16 GB Dual-Channel DDR4-3200 (2×8 GB)** | Slot 1 (`P0 CHANNEL A`): Micron `8ATF1G64HZ-3G2R1` 8 GB @ 3200 MT/s. Slot 2 (`P0 CHANNEL B`): `D22.2756BS.001` 8 GB @ 3200 MT/s. `14.43 GiB` OS-visible + `512 MiB` BIOS UMA VRAM. Default GTT was `7.22 GiB` → tuned via `ttm.pages_limit=2621440` to **`10 GiB`** dynamic GTT. Practical bandwidth: ~35–42 GB/s. |
| **NVMe SSD** | **Gigabyte `GP-GSM2NE3256GNTD` (256 GB / 238.5 GiB)** | Controller: **Phison PS5013-E13 PCIe 3.0 x4 (DRAM-less, HMB=1 active)**, rated **300 TBW**, 1700 MB/s read / 1100 MB/s write. LBA formats: `512 B` (`rp=0x02`) and native `4096 B` (`4Kn`, `rp=0x01` Better). |
| **Wi-Fi / LAN** | Realtek `RTL8822CE` (`10ec:c822`, `rtw88_8822ce`) + `RTL8111/8168` GbE (`r8169`) | Wi-Fi needs `rtw88_pci disable_aspm=y disable_msi=y`, `rtw88_core disable_lps_deep=y`, `wifi.powersave = false`, + cold boot. |
| **Battery** | `BAT1` (`PABAS0241231`, 11.34 V Li-ion) | Design: `3620 mAh`, Current Full: `2617 mAh` (**72.3% health**). Keep thermal ceiling conservative (82 °C / 18 W default). |

## Baseline NVMe SMART Snapshot (Before NixOS Install)
- **Endurance used:** `12%` (`avail_spare = 100%`, `media_errors = 0`)
- **Total data written / read:** `27.46 TB` written / `29.69 TB` read across `11,349` power-on hours
- **Controller temperature:** Idle `44–47 °C`, light-load peak `56 °C` (Warning threshold: `70 °C`, Critical: `80 °C`, throttle time: `0`)
- **Power cycles / Unsafe shutdowns:** `1,883` cycles / **`479` unsafe shutdowns** (reason for Btrfs CoW + balanced 10 s writeback + 30 min `psd` resync)

## Verified Stable Sysfs Sensor Paths (Used by Waybar)
Do not use `/sys/class/hwmon/hwmonN` indices (they renumber across boots). Verified stable PCI paths:
- **CPU (`k10temp`):** `/sys/devices/pci0000:00/0000:00:18.3/hwmon` → `temp1_input` *(note `/hwmon` subdir exists)*
- **NVMe (`nvme0`):** `/sys/devices/pci0000:00/0000:00:02.3/0000:03:00.0/nvme/nvme0` → `temp2_input` *(note NO `/hwmon` subdir; `hwmon*` sits directly under `nvme0/`)*
- **iGPU (`amdgpu`):** `/sys/devices/pci0000:00/0000:00:08.1/0000:04:00.0/hwmon` → `temp1_input`
- **HP Fan (`hp-wmi`):** `/sys/devices/platform/hp-wmi` (`fan1_input`, `fan2_input`)

## Upgradeability Notes
- **M.2 Slot:** 1× M.2 2280 PCIe 3.0 x4 (occupied by the 256 GB Gigabyte drive). **#1 upgrade priority** if budget allows: 1 TB DRAM-cached cool TLC NVMe (e.g., SK hynix Gold P31, Samsung 970 EVO Plus, WD Black SN850X).
- **RAM Slots:** 2× DDR4-3200 SO-DIMM (both occupied with 8 GB sticks). Upgrading to 32 GB requires a 2×16 GB kit — lower priority since dual-channel bandwidth is already maximized; only needed if running 14B–20B local models.
