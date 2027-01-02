# NixOS 26.11 Bare-Metal AI, Coding Agents & PhD Research Workstation (`hp255g9`)

Tailored specifically for this **HP 255 15.6" G9 Notebook PC**:
- **CPU:** AMD Ryzen 5 5625U (Zen 3, 6C/12T) — `amd_pstate=active` + `ryzenadj` 18 W / 82 °C thermal cap
- **iGPU:** AMD Radeon Vega 7 (`gfx90c`) — Mesa RADV Vulkan + **10 GiB dynamic GTT** (`ttm.pages_limit=2621440`)
- **RAM:** 2×8 GB Dual-Channel DDR4-3200 — **75% ZRAM (`zstd`)**, ~350–450 MB Niri desktop
- **NVMe:** Gigabyte GP-GSM2NE3256GNTD (256 GB Phison E13 DRAM-less, 300 TBW) — **LUKS2 (`allowDiscards`) + Btrfs `zstd:1` + `noatime` + `tmpfs /tmp` + `psd` browser RAM sync + Btrfs `+C` NOCOW on GGUF models**
- **Wi-Fi:** Realtek RTL8822CE — `rtw88_pci disable_aspm=y` stability tuning
- **Desktop & Shell:** Mostly-factory **Niri** + **Waybar** (live CPU/NVMe temps) + **Kitty** + **Zsh / Oh My Zsh / Powerlevel10k** + **Zellij**

> **Repository Docs for Future Sessions:** See [`AGENTS.md`](AGENTS.md) and [`context/`](context/) (`PROJECT_AIM.md`, `HARDWARE_PROFILE.md`, `INVARIANTS_AND_GOTCHAS.md`, `ARCHITECTURE_MAP.md`) plus [`HARDWARE_BLUEPRINT.md`](HARDWARE_BLUEPRINT.md).

---

## Passwords & Credentials Overview (100% Interactive — Zero Secrets in Repo)

**No passwords are pre-configured anywhere in this repository.** Every password is chosen interactively by you in the terminal during installation:

| # | Password You Set | When You Are Prompted | What It Unlocks |
| :-: | :--- | :--- | :--- |
| **1** | **LUKS2 Disk Encryption Passphrase** | **Step 5 (`disko`)** — `askPassword = true` prompts you to enter + confirm it to encrypt `/dev/nvme0n1`, then enter it once more to unlock the volume for Btrfs formatting. | Decrypts your SSD at early boot (typed once on every power-on). |
| **2** | **`root` Password** | **Step 6 (end of `nixos-install`)** — automatically asks `New password:` / `Retype new password:`. | Root / emergency TTY recovery account. |
| **3** | **`tanvir` User Login Password** | **Step 7 (`passwd tanvir`)** — you run this explicitly before rebooting. | Your `tuigreet` desktop login, `sudo`, and `swaylock` lock screen. |

*(Username `tanvir`, hostname `hp255g9`, email `tanvirahmedkhan74@gmail.com`, and timezone `Asia/Dhaka` are set in [`flake.nix`](flake.nix).)*

---

## Step 0 — Pre-Wipe Safety Checklist (Do This on Ubuntu Before Rebooting)

1. **Keep the laptop plugged into AC power** for the entire install.
2. **Back up all personal data** off `/dev/nvme0n1` (papers, Zotero library, browser bookmarks/passwords, notes, repos).
3. **Back up your SSH key** (`~/.ssh/id_ed25519` and `~/.ssh/id_ed25519.pub`) onto an external drive if you want to reuse the same GitHub key on NixOS (otherwise you can generate a fresh key after boot).
4. **Check repo visibility:** Confirm https://github.com/tanvirahmedkhan74/nix is **Public** (or have a GitHub Personal Access Token ready if Private, or copy `~/nix` onto your Ventoy USB data partition `/dev/sda1` next to the ISO as an offline fallback).
5. **Keep this page open on your phone** while booting the live ISO.

---

## Step 1 — HP 255 G9 BIOS (`F10`) & Booting Ventoy GPT (`F9`)

1. Reboot and repeatedly tap **`F10`** as soon as the HP logo appears to enter **BIOS Setup**.
2. Verify these settings:
   - **Secure Boot:** `Disabled` *(required for `systemd-boot`)*
   - **UMA Frame Buffer Size** *(if shown)*: keep at **`512 MB`** *(lets Linux TTM share up to 10 GiB GTT dynamically only when an LLM runs)*
   - **Adaptive Battery Optimizer** *(if shown)*: `Enabled` *(protects the 72.3%-health battery)*
3. Save & exit (`F10`), then immediately tap **`F9`** (**Boot Device Options**) and pick your **UEFI USB Flash Drive (Ventoy)**.
4. In the **Ventoy menu**:
   - Select your **NixOS 26.11 Minimal ISO** (`nixos-minimal-26.11.*-x86_64-linux.iso`).
   - Pick **`Boot in normal mode`**.
   - *(Fallback: If normal mode ever hangs on `Waiting for device /dev/disk/by-label/nixos-minimal-...`, reboot into Ventoy and choose **`Boot in grub2 mode`** instead.)*
5. At the NixOS installer menu, press **Enter** to boot the live shell (`nixos@nixos`).

---

## Step 2 — Connect to the Internet on the Minimal Live ISO

- **Option A — Ethernet (Fastest, zero setup):** Plug an Ethernet cable into the HP 255 G9 RJ-45 port — DHCP connects automatically.
- **Option B — Wi-Fi (`wpa_supplicant` + `wpa_cli`):**
  ```bash
  sudo systemctl start wpa_supplicant
  wpa_cli
  ```
  Inside the `wpa_cli` prompt, enter these lines (replacing SSID and password):
  ```text
  add_network
  set_network 0 ssid "YOUR_WIFI_NAME"
  set_network 0 psk "YOUR_WIFI_PASSWORD"
  enable_network 0
  status
  quit
  ```
  *(Wait ~5 seconds for DHCP to assign an IP.)*
- **Verify internet works before continuing:**
  ```bash
  ping -c 3 cache.nixos.org
  ```
  *(If `ping` fails, check `ip a` and verify the SSID/password in `wpa_cli`.)*

---

## Step 3 — Fetch Your `~/nix` Repository

- **Option A — Public GitHub repo (default):**
  ```bash
  nix-shell -p git --run "git clone https://github.com/tanvirahmedkhan74/nix.git ~/nix"
  cd ~/nix
  ```
- **Option B — Private GitHub repo (with Personal Access Token):**
  ```bash
  nix-shell -p git --run "git clone https://tanvirahmedkhan74:<YOUR_GITHUB_PAT>@github.com/tanvirahmedkhan74/nix.git ~/nix"
  cd ~/nix
  ```
- **Option C — Offline copy placed on your Ventoy USB (`sda1`):**
  ```bash
  lsblk -f
  sudo mkdir -p /tmp/ventoy && sudo mount /dev/sda1 /tmp/ventoy
  cp -r /tmp/ventoy/nix ~/nix && cd ~/nix
  sudo umount /tmp/ventoy
  ```

---

## Step 4 — Optional: Switch NVMe to Native 4Kn Sectors

Your Gigabyte GP-GSM2NE3256GNTD defaults to `512 B` sectors (`rp=0x02`) and supports faster native `4096 B` (`4Kn`, `rp=0x01` Better) as LBA Format 1. *(Destructive — erases `/dev/nvme0n1`! Skip directly to Step 5 if you prefer defaults.)*

```bash
# Verify LBA Format 1 reports "Data Size: 4096":
nix-shell -p nvme-cli --run "sudo nvme id-ns /dev/nvme0n1 -H | grep 'LBA Format'"

# Run ONLY if LBA Format 1 is 4096 bytes:
nix-shell -p nvme-cli --run "sudo nvme format -l 1 /dev/nvme0n1"
```

---

## Step 5 — Wipe, Encrypt (LUKS2) & Partition (Btrfs `zstd:1`) via Disko

> **WARNING:** This permanently erases `/dev/nvme0n1` (your Ubuntu install). First check `lsblk` to confirm `/dev/nvme0n1` is your 238.5 GiB Gigabyte NVMe and `/dev/sda` is your Ventoy USB.

```bash
lsblk
sudo nix --extra-experimental-features "nix-command flakes" \
  run github:nix-community/disko/latest -- \
  --mode destroy,format,mount \
  --flake ~/nix#hp255g9
```

- **Interactive LUKS2 Passphrase Prompt (Password #1):**
  1. `cryptsetup` asks you to **enter and verify** your new LUKS2 disk-encryption passphrase (nothing echoes as you type).
  2. Immediately after formatting LUKS2, it asks you to **enter that same passphrase once more** to unlock `cryptroot` so Disko can create the Btrfs subvolumes inside it.
- **Verify all 6 mount points are active under `/mnt`:**
  ```bash
  lsblk -f /dev/nvme0n1
  findmnt -R /mnt
  ```
  Expected mounts: `/mnt` (`/@`), `/mnt/boot` (`vfat`), `/mnt/home` (`/@home`), `/mnt/nix` (`/@nix`), `/mnt/var/log` (`/@log`), and `/mnt/var/lib/llama-swap` (`/@models`).

---

## Step 6 — Dry-Evaluate Flake & Install NixOS 26.11

Run a fast dry evaluation first (verifies everything evaluates cleanly before downloading), then install:

```bash
# 1. Dry-evaluate the entire system (also generates ~/nix/flake.lock):
nix --extra-experimental-features "nix-command flakes" \
  eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath

# 2. Install NixOS 26.11 onto /mnt (downloads prebuilt binaries from cache.nixos.org):
sudo NIX_CONFIG="experimental-features = nix-command flakes" \
  nixos-install --flake ~/nix#hp255g9
```

- **Interactive `root` Password Prompt (Password #2):** At the end of `nixos-install`, enter and confirm your `root` password.

---

## Step 7 — Set Your `tanvir` Login Password & Copy `~/nix` to the New System

**Do NOT skip `passwd tanvir`** — `tuigreet`, `sudo`, and `swaylock` all require it!

```bash
# Interactive user password prompt (Password #3):
sudo nixos-enter --root /mnt -c 'passwd tanvir'

# Copy ~/nix (including the generated flake.lock) into your new home directory:
sudo cp -r ~/nix /mnt/home/tanvir/nix
sudo nixos-enter --root /mnt -c 'chown -R tanvir:users /home/tanvir/nix'
```

---

## Step 8 — Full Cold Power-Off (Required for Realtek RTL8822CE!)

Perform a **full shutdown** (NOT `reboot`) so the Realtek RTL8822CE Wi-Fi card clears its PCIe ASPM hardware state:

```bash
sudo poweroff
```

Unplug the Ventoy USB drive, wait **5 seconds**, and press the power button.

---

## Step 9 — First-Boot Walkthrough & Full Verification Checklist

1. **Early boot:** Enter your **LUKS2 disk passphrase** (Password #1).
2. **Login (`tuigreet`):** Enter username **`tanvir`** and your **user password** (Password #3) — you'll land straight in **Niri** with **Waybar** at the top.
3. **Connect Wi-Fi:** Click the `nm-applet` tray icon in Waybar, or press **`Super + Enter`** to open **Kitty** and run `nmtui`.
4. **Powerlevel10k setup:** On first Kitty open, follow the quick 30-second Powerlevel10k prompt wizard (or run `p10k configure` anytime).
5. **Run all 6 hardware & AI verification checks:**

   ```bash
   # 1. Thermal, ZRAM, 10 GiB GTT & service health check:
   sys-health
   # Expected: GTT = 10240 MiB, zram0 active (~10.8G), llama-swap = active

   # 2. Realtek RTL8822CE ASPM fix active:
   cat /sys/module/rtw88_pci/parameters/disable_aspm
   # Expected: Y

   # 3. Btrfs NOCOW (+C) on GGUF models folder (while / stays zstd:1):
   lsattr -d /var/lib/llama-swap/models
   # Expected: contains 'C'

   # 4. Vulkan Radeon Vega 7 GPU visible:
   vulkaninfo --summary | grep -iE "deviceName|driverInfo"

   # 5. Live local HuggingFace GGUF pull + Vulkan GPU inference (~2.8 GB first pull; auto-unloads after 5m idle):
   curl http://127.0.0.1:8080/v1/chat/completions \
     -H "Content-Type: application/json" \
     -d '{"model":"qwen3-4b","messages":[{"role":"user","content":"Reply in one short sentence: confirm Vulkan local inference works."}]}'

   # 6. Install fast-moving CLI coding agents & PDF-to-Markdown tools (into ~/.local/):
   install-ai-tools
   ```

6. **Reconnect GitHub & Pin `flake.lock`:**
   - Either restore your backed-up `~/.ssh/id_ed25519*` (with `chmod 700 ~/.ssh && chmod 600 ~/.ssh/id_ed25519`) OR generate a fresh key with `ssh-keygen -t ed25519 -C "tanvirahmedkhan74@gmail.com"` and add `~/.ssh/id_ed25519.pub` to https://github.com/settings/ssh/new.
   - Switch `~/nix` remote to SSH and push `flake.lock`:
     ```bash
     cd ~/nix
     git remote set-url origin git@github.com:tanvirahmedkhan74/nix.git
     git add flake.lock && git commit -m "Pin flake.lock from NixOS 26.11 install" && git push
     ```

---

## Troubleshooting & Recovery (From the Live USB)

- **If `nixos-install` is interrupted (e.g. Wi-Fi drop) AFTER Disko already formatted the disk:** Do **NOT** re-run `destroy,format,mount`! Simply unlock & remount your existing LUKS2 + Btrfs volumes and resume `nixos-install`:
  ```bash
  sudo nix --extra-experimental-features "nix-command flakes" \
    run github:nix-community/disko/latest -- \
    --mode mount --flake ~/nix#hp255g9
  sudo NIX_CONFIG="experimental-features = nix-command flakes" \
    nixos-install --flake ~/nix#hp255g9
  ```
- **If you forgot `passwd tanvir` before rebooting:** Either log in as `root` on `TTY2` (`Ctrl + Alt + F2`) and run `passwd tanvir`, or boot the live USB, run `disko --mode mount`, and run `sudo nixos-enter --root /mnt -c 'passwd tanvir'`.
- **If any optional app in `modules/academic-dev.nix` ever fails to evaluate/fetch:** Edit `~/nix/modules/academic-dev.nix` with `nano` on the live ISO, comment out that line, and re-run Step 6.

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
- **Local vs. Cloud Agents:** Run `local-ai` (or `opencode`) for the interactive local TUI with fuzzy `/models` selection and `/` slash-command suggestions; pass another agent after `local-ai` (e.g. `local-ai aider --model openai/qwen2.5-coder-7b`) or run any ad-hoc HuggingFace GGUF with `hf-run org/repo-GGUF:Q4_K_M`
- **System Updates & Cleanup:** `rebuild` (`sudo nixos-rebuild switch --flake ~/nix#hp255g9`), `clean-nix` (prune generations > 7d + hardlink-dedup), `ssd-health` (check Phison E13 SMART wear)
