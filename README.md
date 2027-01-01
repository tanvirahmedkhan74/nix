# NixOS 26.11 Bare-Metal AI, Coding Agents & PhD Research Workstation (`hp255g9`)

Tailored specifically for this **HP 255 15.6" G9 Notebook PC**:
- **CPU:** AMD Ryzen 5 5625U (Zen 3, 6C/12T) — `amd_pstate=active` + `ryzenadj` 18 W / 82 °C thermal cap
- **iGPU:** AMD Radeon Vega 7 (`gfx90c`) — Mesa RADV Vulkan + **10 GiB dynamic GTT** (`ttm.pages_limit=2621440`)
- **RAM:** 2×8 GB Dual-Channel DDR4-3200 — **75% ZRAM (`zstd`)**, ~350–450 MB Niri desktop
- **NVMe:** Gigabyte GP-GSM2NE3256GNTD (256 GB Phison E13 DRAM-less, 300 TBW) — **LUKS2 (`allowDiscards`) + Btrfs `zstd:1` + `noatime` + `tmpfs /tmp` + `psd` browser RAM sync + Btrfs `+C` NOCOW on GGUF models**
- **Wi-Fi:** Realtek RTL8822CE — `rtw88_pci disable_aspm=y` stability tuning

---

## 0. Before You Wipe: Customize & Back Up

1. **Edit 4 fields in `flake.nix`** (lines 20–27) if you want a different username, email, hostname, or timezone:
   - Default `username = "tanvir"`, `hostname = "hp255g9"`, `timeZone = "Asia/Dhaka"`.
   - Update `email` to your real Git / Overleaf / academic email.
2. **Back up everything from Ubuntu** (papers, Zotero library, `~/.ssh`, browser bookmarks, AND this `~/nix` folder) to an external drive or private GitHub repository:
   ```bash
   cd ~/nix
   git add -A && git commit -m "Initial HP 255 G9 NixOS 26.11 flake"
   # Push to GitHub (recommended) OR copy this folder onto a second USB stick
   ```

---

## 1. Create the NixOS 26.11 Minimal Installer USB

1. Download the **NixOS 26.11 Minimal ISO (`x86_64-linux`)** from https://nixos.org/download/.
2. Plug in your 8 GB USB stick (verify device name with `lsblk` — e.g. `/dev/sda` — **double-check it is NOT `/dev/nvme0n1`!**):
   ```bash
   sudo dd if=~/Downloads/nixos-minimal-26.11.*-x86_64-linux.iso of=/dev/sda bs=4M status=progress oflag=sync
   ```

---

## 2. HP BIOS Settings (`F10` on Power-On)

Reboot, tap **`F10`** to open HP Setup, and verify:
- **Secure Boot:** `Disabled` (required for standard `systemd-boot`)
- **UMA Frame Buffer Size** (if visible): keep at `512 MB` (lets Linux TTM allocate up to 10 GiB GTT dynamically only when running LLMs)
- **Adaptive Battery Optimizer** (if visible): `Enabled` (protects the 72.3%-health battery while plugged in)
- Save & exit (`F10`), then tap **`F9`** (Boot Menu) and boot your **UEFI USB Flash Drive**.

---

## 3. Bare-Metal Installation (From the NixOS Live ISO)

### Step A — Connect to Wi-Fi (or plug in Ethernet)
```bash
# If using Wi-Fi on the minimal ISO:
sudo systemctl start wpa_supplicant
wpa_cli
# Inside wpa_cli:
#   add_network
#   set_network 0 ssid "YOUR_WIFI_SSID"
#   set_network 0 psk "YOUR_WIFI_PASSWORD"
#   enable_network 0
#   quit
ping -c 3 cache.nixos.org
```
*(Tip: Using an Ethernet cable on the HP 255 G9's RTL8111 port works instantaneously with zero setup!)*

### Step B — Fetch Your Flake Repo
```bash
# Option 1: From GitHub
nix-shell -p git --run "git clone https://github.com/tanvirahmedkhan74/nix.git ~/nix"
cd ~/nix

# Option 2: From a second USB drive (check lsblk for its partition, e.g. /dev/sdb1)
# sudo mkdir -p /tmp/usb && sudo mount /dev/sdb1 /tmp/usb
# cp -r /tmp/usb/nix ~/nix && cd ~/nix
```

### Step C — Optional: Switch NVMe to Faster Native 4Kn Sectors
*(Destructive — wipes the SSD! Skip if unsure.)*
```bash
# Confirm LBA Format 1 is 4096 bytes ("Best/Better" relative performance):
nix-shell -p nvme-cli --run "sudo nvme id-ns /dev/nvme0n1 -H | grep 'LBA Format'"
# If Format 1 shows 4096 bytes (Data Size: 4096):
nix-shell -p nvme-cli --run "sudo nvme format -l 1 /dev/nvme0n1"
```

### Step D — Partition, Encrypt (LUKS2) & Format (Btrfs `zstd:1`) via Disko
> **Warning:** This permanently erases `/dev/nvme0n1`. `disko` will prompt you interactively to choose and confirm your **LUKS2 disk-encryption passphrase**.

```bash
sudo nix --extra-experimental-features "nix-command flakes" \
  run github:nix-community/disko -- \
  --mode destroy,format,mount \
  ./hosts/hp255g9/disko.nix
```

Verify mounts look right (`/mnt`, `/mnt/boot`, `/mnt/home`, `/mnt/nix`, `/mnt/var/log`, `/mnt/var/lib/llama-swap`):
```bash
lsblk -f /dev/nvme0n1
findmnt -R /mnt
```

### Step E — Dry-Evaluate & Install NixOS 26.11
```bash
# 1. Optional quick check that the entire flake evaluates cleanly:
nix --extra-experimental-features "nix-command flakes" \
  eval .#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath

# 2. Install NixOS (downloads binaries from cache.nixos.org, prompts for root password at end):
sudo nixos-install --flake .#hp255g9
```

### Step F — Set Your User Password & Copy Flake Into `/home/tanvir/nix`
**Do not skip setting your user password** — `tuigreet` uses it to log you into Niri:
```bash
sudo nixos-enter --root /mnt -c 'passwd tanvir'
sudo cp -r ~/nix /mnt/home/tanvir/nix
sudo nixos-enter --root /mnt -c 'chown -R tanvir:users /home/tanvir/nix'
```

### Step G — Full Cold Power-Off (Important for Realtek RTL8822CE!)
```bash
sudo poweroff
```
Unplug the installer USB, wait 5 seconds, and press the power button. (A full cold boot resets PCIe ASPM state cleanly for the Realtek RTL8822CE Wi-Fi card.)

---

## 4. First-Boot Verification Checklist

Log in at `tuigreet` (you'll land directly in **Niri** with **Waybar** at the top), press **`Super + Enter`** to open **Kitty** (Powerlevel10k's quick interactive wizard will run on first open—or run `p10k configure` anytime), and run:

1. **All-in-one system health check** (CPU/NVMe temps, ZRAM, 10 GiB GTT, `amd-pstate-epp`, `llama-swap`):
   ```bash
   sys-health
   ```
   - Confirm **`GTT: ... / 10240 MiB`** (10 GiB dynamic pool unlocked).
   - Confirm **`zram0`** is active (~10.8 GiB) with no disk swap.
   - Confirm **`llama-swap: active`**.

2. **Verify Realtek Wi-Fi ASPM fix:**
   ```bash
   cat /sys/module/rtw88_pci/parameters/disable_aspm
   # Expected: Y
   ```

3. **Verify Btrfs NOCOW (`+C`) on GGUF models folder (while `/` stays `zstd:1`):**
   ```bash
   lsattr -d /var/lib/llama-swap/models
   # Expected: contains 'C' (e.g. ---------------C------)
   ```

4. **Verify Vulkan Vega 7 GPU detection:**
   ```bash
   vulkaninfo --summary | grep -iE "deviceName|driverInfo"
   ```

5. **Test automatic HuggingFace GGUF pull + Vulkan GPU inference:**
   *(First call downloads `Qwen3-4B-GGUF:Q4_K_M` (~2.8 GB) directly into `/var/lib/llama-swap/models` and auto-unloads after 5 min idle.)*
   ```bash
   curl http://127.0.0.1:8080/v1/chat/completions \
     -H "Content-Type: application/json" \
     -d '{"model":"qwen3-4b","messages":[{"role":"user","content":"Reply in one short sentence: confirm Vulkan local inference works."}]}'
   ```
   Watch live iGPU utilization and GTT usage in another terminal with `amdgpu_top`.

6. **Install bleeding-edge CLI Coding Agents & Academic PDF Parsers (`uv` + `npm`):**
   ```bash
   install-ai-tools
   ```
   Installs `claude-code`, `codex`, `gemini-cli`, `opencode`, `aider-chat`, `docling`, and `pymupdf4llm` cleanly into `~/.local/`.

---

## 5. Daily Workflow & Shortcuts Cheat Sheet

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
- **System Updates & Cleanup:** `rebuild` (`nixos-rebuild switch`), `clean-nix` (prune generations > 7d + hardlink-dedup), `ssd-health` (check Phison E13 SMART wear)
