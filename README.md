# NixOS 26.11 Bare-Metal AI, Coding Agents & PhD Research Workstation (`hp255g9`)

Tailored specifically for this **HP 255 15.6" G9 Notebook PC**:
- **CPU:** AMD Ryzen 5 5625U (Zen 3, 6C/12T) — `amd_pstate=active` + `ryzenadj` 18 W / 82 °C thermal cap
- **iGPU:** AMD Radeon Vega 7 (`gfx90c`) — Mesa RADV Vulkan + **10 GiB dynamic GTT** (`ttm.pages_limit=2621440`)
- **RAM:** 2×8 GB Dual-Channel DDR4-3200 — **75% ZRAM (`zstd`)**, ~350–450 MB Niri desktop
- **NVMe:** Gigabyte GP-GSM2NE3256GNTD (256 GB Phison E13 DRAM-less, 300 TBW) — **LUKS2 (`allowDiscards`) + Btrfs `zstd:1` + `noatime` + `tmpfs /tmp` + `psd` browser RAM sync + Btrfs `+C` NOCOW on GGUF models**
- **Wi-Fi:** Realtek RTL8822CE — `rtw88_pci disable_aspm=y` stability tuning
- **Desktop & Shell:** Mostly-factory **Niri** + **Waybar** (live CPU/NVMe temps) + **Kitty** + **Zsh / Oh My Zsh / Powerlevel10k** + **Zellij**

---

## Step 0 — Pre-Wipe Safety Checklist (Do This on Ubuntu First!)

1. **Back up all personal data** from Ubuntu (papers, Zotero database, browser bookmarks/passwords, notes, project repos).
2. **Back up your SSH key** (`~/.ssh/id_ed25519` and `~/.ssh/id_ed25519.pub`) onto an external drive or encrypted backup if you want to reuse the same GitHub key on NixOS.
3. **Optional Offline Fallback:** Copy this `~/nix` folder onto your Ventoy USB data partition (`/dev/sda1`, right beside the NixOS ISO) so you have a local copy even if your GitHub repo is private.
4. **Keep a phone/second screen handy** with this `README.md` open at https://github.com/tanvirahmedkhan74/nix while running the minimal TTY installer.

---

## Step 1 — HP 255 G9 BIOS Setup & Booting Ventoy GPT

1. Reboot your laptop and repeatedly tap **`F10`** as soon as the HP logo appears to enter **BIOS Setup**.
2. Check/set these options:
   - **Secure Boot:** `Disabled` *(required for `systemd-boot`)*
   - **UMA Frame Buffer Size** *(if shown)*: keep at **`512 MB`** *(so Linux TTM dynamically shares up to 10 GiB GTT only when an LLM runs)*
   - **Adaptive Battery Optimizer** *(if shown)*: `Enabled` *(protects the 72.3%-health battery while plugged in)*
3. Save & exit (`F10`), then immediately tap **`F9`** (**Boot Device Options**) and choose your **UEFI USB Flash Drive (Ventoy)**.
4. In the **Ventoy menu**:
   - Select your **NixOS 26.11 Minimal ISO** (`nixos-minimal-26.11.*-x86_64-linux.iso`).
   - Choose **`Boot in normal mode`**.
   - *(Tip: If normal mode ever stalls on `Waiting for device /dev/disk/by-label/nixos-minimal-...`, reboot into Ventoy and choose **`Boot in grub2 mode`** instead.)*
5. At the NixOS installer boot menu, press **Enter** to boot the live shell (`nixos@nixos`).

---

## Step 2 — Connect to the Internet on the Minimal Live ISO

- **Fastest / Zero-Config:** Plug an Ethernet cable into the HP 255 G9's RJ-45 port — DHCP connects automatically.
- **Wi-Fi (Realtek RTL8822CE):**
  ```bash
  sudo systemctl start wpa_supplicant
  wpa_cli
  ```
  Inside the `wpa_cli` prompt, type:
  ```text
  add_network
  set_network 0 ssid "YOUR_WIFI_NAME"
  set_network 0 psk "YOUR_WIFI_PASSWORD"
  enable_network 0
  quit
  ```
- **Verify connectivity** before proceeding:
  ```bash
  ping -c 3 cache.nixos.org
  ```

---

## Step 3 — Fetch Your `~/nix` Flake Repository

- **Option A — Clone from GitHub (if repo is public):**
  ```bash
  nix-shell -p git --run "git clone https://github.com/tanvirahmedkhan74/nix.git ~/nix"
  cd ~/nix
  ```
- **Option B — If your GitHub repo is private (use a GitHub Personal Access Token):**
  ```bash
  nix-shell -p git --run "git clone https://tanvirahmedkhan74:<YOUR_GITHUB_PAT>@github.com/tanvirahmedkhan74/nix.git ~/nix"
  cd ~/nix
  ```
- **Option C — If you copied `nix/` onto your Ventoy USB (`sda1`):**
  ```bash
  lsblk -f
  sudo mkdir -p /tmp/ventoy && sudo mount /dev/sda1 /tmp/ventoy
  cp -r /tmp/ventoy/nix ~/nix && cd ~/nix
  sudo umount /tmp/ventoy
  ```

---

## Step 4 — Optional: Switch NVMe to Native 4Kn Sectors

Your Gigabyte GP-GSM2NE3256GNTD currently uses `512 B` sectors (`rp=0x02`) and advertises `4096 B` (`4Kn`, `rp=0x01` Better) as LBA Format 1. *(Destructive — erases the SSD! Skip straight to Step 5 if you prefer to keep defaults.)*

```bash
# Confirm LBA Format 1 shows "Data Size: 4096":
nix-shell -p nvme-cli --run "sudo nvme id-ns /dev/nvme0n1 -H | grep 'LBA Format'"

# Only if Format 1 is 4096 bytes:
nix-shell -p nvme-cli --run "sudo nvme format -l 1 /dev/nvme0n1"
```

---

## Step 5 — Wipe, Encrypt (LUKS2) & Partition (Btrfs `zstd:1`) via Disko

> **WARNING:** This permanently destroys everything on `/dev/nvme0n1` (your Ubuntu install). Confirm with `lsblk` that `/dev/nvme0n1` is your 238.5 GiB Gigabyte SSD and `/dev/sda` is your Ventoy USB!

```bash
sudo nix --extra-experimental-features "nix-command flakes" \
  run github:nix-community/disko/latest -- \
  --mode destroy,format,mount \
  --flake ~/nix#hp255g9
```

- When prompted by `cryptsetup`, **enter and confirm your LUKS2 disk-encryption passphrase** (you will type this once on every boot).
- Verify all 6 mount points are active under `/mnt`:
  ```bash
  lsblk -f /dev/nvme0n1
  findmnt -R /mnt
  ```
  You should see `/mnt` (`/@`), `/mnt/boot` (`vfat`), `/mnt/home` (`/@home`), `/mnt/nix` (`/@nix`), `/mnt/var/log` (`/@log`), and `/mnt/var/lib/llama-swap` (`/@models`).

---

## Step 6 — Dry-Evaluate Flake & Install NixOS 26.11

First run a fast dry evaluation to confirm zero evaluation errors before downloading packages, then run `nixos-install`:

```bash
# 1. Dry-evaluate the entire system closure (catches any flake/option issue immediately):
nix --extra-experimental-features "nix-command flakes" \
  eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath

# 2. Install NixOS onto /mnt (downloads prebuilt binaries from cache.nixos.org):
sudo NIX_CONFIG="experimental-features = nix-command flakes" \
  nixos-install --flake ~/nix#hp255g9
```

- At the end of `nixos-install`, it will prompt you to set the **`root` password**.

---

## Step 7 — Set Your `tanvir` Login Password & Copy `~/nix` Into the New System

**Do NOT skip setting your user password** — `tuigreet` needs it to log you into Niri:

```bash
sudo nixos-enter --root /mnt -c 'passwd tanvir'
sudo cp -r ~/nix /mnt/home/tanvir/nix
sudo nixos-enter --root /mnt -c 'chown -R tanvir:users /home/tanvir/nix'
```

*(If you copied `~/nix` with an HTTPS remote and want SSH push ready later, you can restore `~/.ssh` after first boot.)*

---

## Step 8 — Full Cold Power-Off (Required for Realtek RTL8822CE!)

Do a **full shutdown** (not `reboot`) so the Realtek RTL8822CE Wi-Fi card clears its PCIe ASPM state cleanly:

```bash
sudo poweroff
```

Unplug the Ventoy USB drive, wait **5 seconds**, and press the power button.

---

## Step 9 — First-Boot Walkthrough & Verification Checklist

1. Enter your **LUKS2 disk-encryption passphrase** at the early boot prompt.
2. At the **`tuigreet`** TUI login screen, enter username **`tanvir`** and your password — you'll drop straight into **Niri** with **Waybar** at the top.
3. Click the Wi-Fi tray icon (`nm-applet`) or run `nmtui` to connect to Wi-Fi.
4. Press **`Super + Enter`** to open **Kitty** (`Zsh` + `Oh My Zsh` + `Powerlevel10k`). Complete the quick 30-second Powerlevel10k style wizard (or run `p10k configure` anytime).
5. Run these 6 verification checks:

   ```bash
   # 1. All-in-one thermal, ZRAM, 10 GiB GTT & service check:
   sys-health
   # Confirm: GTT = 10240 MiB, zram0 active (~10.8G), llama-swap = active

   # 2. Realtek RTL8822CE ASPM fix active:
   cat /sys/module/rtw88_pci/parameters/disable_aspm
   # Expected: Y

   # 3. Btrfs NOCOW (+C) on GGUF models folder (while / stays zstd:1):
   lsattr -d /var/lib/llama-swap/models
   # Expected: contains 'C'

   # 4. Vulkan Vega 7 GPU detection:
   vulkaninfo --summary | grep -iE "deviceName|driverInfo"

   # 5. Live local HuggingFace GGUF pull + Vulkan GPU inference (~2.8 GB first pull, auto-unloads after 5m idle):
   curl http://127.0.0.1:8080/v1/chat/completions \
     -H "Content-Type: application/json" \
     -d '{"model":"qwen3-4b","messages":[{"role":"user","content":"Reply in one short sentence: confirm Vulkan local inference works."}]}'

   # 6. Install fast-moving CLI coding agents & PDF parsers (Claude Code, Codex, Gemini CLI, OpenCode, Aider, Docling, PyMuPDF4LLM):
   install-ai-tools
   ```

---

## Troubleshooting & Recovery Tips (From the Live USB)

- **If `nixos-install` gets interrupted (e.g. Wi-Fi drops) after Disko already formatted the disk:** Do **NOT** re-run `destroy,format,mount`! Simply remount your existing LUKS2 + Btrfs partitions and re-run `nixos-install`:
  ```bash
  sudo nix --extra-experimental-features "nix-command flakes" \
    run github:nix-community/disko/latest -- \
    --mode mount --flake ~/nix#hp255g9
  sudo NIX_CONFIG="experimental-features = nix-command flakes" \
    nixos-install --flake ~/nix#hp255g9
  ```
- **If any optional app in `modules/academic-dev.nix` ever fails to download:** Edit `~/nix/modules/academic-dev.nix` with `nano` on the live ISO, comment out that single line, and re-run Step 6.

---

## Daily Workflow & Shortcuts Cheat Sheet

### Niri Keybinds (Mostly Factory)
| Keybind | Action |
| :--- | :--- |
| `Super + Enter` / `Super + T` | Open **Kitty** terminal (Zsh + Oh My Zsh + Powerlevel10k) |
| `Super + Shift + Enter` | Open **Kitty** directly into a **Zellij** multiplexer session |
| `Super + D` | Open **Fuzzel** app launcher |
| `Super + E` / `Super + W` / `Super + P` | Open **Zed** / **Setzer** (LaTeX) / **Sioyek** (Paper PDF Reader) |
| `Super + B` / `Super + F` | Open **Firefox** / **Thunar** |
| `Super + O` | Toggle Niri Workspace Overview |
| `Super + Left/Right` (or `H/L`) | Scroll horizontally across columns (e.g. Editor \| Live PDF \| Agent Terminal) |
| `Super + R` / `Super + M` | Cycle column width (`33%` / `50%` / `66%` / `100%`) / Maximize |
| `Super + 1..5` | Switch workspace (`1` Code, `2` Writing, `3` Zotero/PDFs, `4` Browser) |
| `Print` / `Ctrl + Print` | Built-in area / full-screen screenshot |
| `Super + Alt + L` | Lock screen (`swaylock`) |
| `Super + Shift + /` | Show full Niri hotkey overlay |

### Built-In Thermal, Writing & Maintenance Commands
- **Thermal / Wattage Profiles:** `power-cool` (12 W / 75 °C silent reading), `power-work` (18 W / 82 °C default), `power-boost` (25 W / 88 °C burst compile)
- **Live Realtime LaTeX / Typst (0 SSD aux churn):** `tex-watch main.tex` (aux files live in `/tmp/latexmk-aux`!) or `typ-watch main.typ` — pair with **Zathura** or **Setzer** + **`lg`** (`lazygit`) for GitHub/Overleaf Git sync
- **Terminal Multiplexer:** `zj` (`zellij`), `zja` (`zellij attach -c work`), or `Super + Shift + Enter`
- **Start a New Reproducible PhD Paper Repo:** Copy `~/nix/templates/paper/*` into your paper repo and run `direnv allow`
- **Local vs. Cloud Agents:** Prefix any OpenAI-compatible CLI agent with `local-ai` (e.g. `local-ai aider --model openai/qwen2.5-coder-7b`) or run any ad-hoc HuggingFace GGUF with `hf-run org/repo-GGUF:Q4_K_M`
- **System Updates & Cleanup:** `rebuild` (`sudo nixos-rebuild switch --flake ~/nix#hp255g9`), `clean-nix` (prune generations > 7d + hardlink-dedup), `ssd-health` (check Phison E13 SMART wear)
