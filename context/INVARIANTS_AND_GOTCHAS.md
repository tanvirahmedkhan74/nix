# Non-Negotiable Invariants & Gotchas (DO NOT BREAK)

Any LLM or human modifying `~/nix` **must preserve** the invariants below. Each one fixes a concrete hardware, storage, thermal, or NixOS 26.11 pitfall already verified on this laptop.

## 1. Storage & SSD Endurance Invariants (256 GB DRAM-less Phison E13)
1. **No disk swapfile or swap partition:** Swap MUST remain pure compressed `zramSwap` (`zstd`, `memoryPercent = 75`) paired with `vm.swappiness = 180` and `vm.page-cluster = 0`.
2. **Never put `"nodatacow"` in `disko.nix` Btrfs `mountOptions`:** On Linux Btrfs, `nodatacow` is filesystem-wide and silently disables `compress=zstd:1` across `/`, `/nix`, and `/home`. Instead, keep `compress=zstd:1,noatime,space_cache=v2,discard=async` on all subvolumes and set per-directory `+C` (NOCOW) ONLY on `/var/lib/llama-swap/models` via `systemd.tmpfiles.rules`.
3. **Keep LUKS2 `allowDiscards = true`:** Required so Btrfs `discard=async` and weekly `fstrim` pass TRIM through LUKS2 to preserve the Phison E13's SLC cache.
4. **Keep writeback moderate (not extreme) + safe SysRq + `earlyoom`:** Because the drive has 479 historical unsafe shutdowns, keep `vm.dirty_writeback_centisecs = 1000` (10 s) / `vm.dirty_expire_centisecs = 2000` (20 s), `kernel.sysrq = 244`, `systemd.oomd.enable = false` with `services.earlyoom`, and `services.psd.resyncTimer = "30min"` — do not stretch writeback to 60 s+.
5. **Keep ephemeral churn in `tmpfs`:** `/tmp` stays `tmpfs` capped at `4G`, `~/.latexmkrc` keeps `$emulate_aux = 1; $aux_dir = '/tmp/latexmk-aux';`, `CCACHE_DIR = "/tmp/ccache"`, and Zellij keeps `session_serialization = false`.
6. **Keep disk budget below 75% (~60 GiB free headroom):** Never install `texliveFull` (~7 GB) or self-hosted Docker Overleaf CE (~10–15 GB). Keep `systemd-boot.configurationLimit = 5`, `nix.settings.auto-optimise-store = true`, and weekly `nix.gc` (`--delete-older-than 7d`).

## 2. Thermal & Power Invariants (Ryzen 5 5625U / HP 255 G9)
1. **NEVER enable `services.thermald`:** It is Intel-only and useless on AMD.
2. **NEVER enable `services.tlp` while `services.power-profiles-daemon` is enabled:** They fight over `amd-pstate-epp` sysfs knobs.
3. **Keep `ryzenadj` hard SMU limits + periodic timer:** `amd-pstate-epp` only sends hints; `ryzenadj-limits.service` + 3-minute timer enforces the physical 18 W STAPM / 82 °C `tctl-temp` ceiling even if the HP EC resets limits on AC/resume.
4. **Keep `nix.settings.cores = 4; max-jobs = 2;`:** Prevents accidental local Nix compilations from pegging all 12 threads at 95 °C.
5. **Realtek RTL8822CE Wi-Fi fix:** Keep `options rtw88_pci disable_aspm=y disable_msi=y`, `options rtw88_core disable_lps_deep=y`, and `networking.networkmanager.wifi.powersave = false`. Note that changes to `rtw88_pci` require a **full power-off cold boot**, not a soft reboot.

## 3. Local AI / Vega 7 (`gfx90c`) Invariants
1. **Use Vulkan (`pkgs.llama-cpp-vulkan`), NOT ROCm:** `gfx90c` is unsupported by official ROCm and ROCm libraries waste gigabytes on the 256 GB SSD.
2. **Keep `ttm.pages_limit=2621440`, `ttm.page_pool_size=2621440` (10 GiB GTT) & `amdgpu.gpu_recovery=1`:** Do NOT switch back to deprecated `amdgpu.gttsize`, and do NOT raise above ~10–11 GiB on 16 GB RAM (or the OS/desktop will OOM during 8B+ inference). Always pass `-np 1 -fa on -ctk q8_0 -ctv q8_0 --cache-ram 512 --ctx-checkpoints 4 --timeout 180` to `llama-server` (defaults are 8 GiB RAM cache, 32 checkpoints, auto slots, and 1-hour timeout).
3. **Keep static `llama-swap` user, cgroup limits & pre-sleep unload:** Because `/var/lib/llama-swap` is a dedicated Btrfs subvolume mountpoint (`/@models`), systemd `DynamicUser` causes bind-mount/permission conflicts and breaks `tmpfiles` `+C` ownership. Keep `SupplementaryGroups = [ "render" "video" ]`, `PrivateDevices = lib.mkForce false`, `MemoryHigh = "9500M"`, `MemoryMax = "11500M"`, `OOMPolicy = "continue"`, `TimeoutStopSec = "20s"`, `llama-swap-pre-sleep.service`, and `systemd.services.llama-swap.environment` (attrset, not `serviceConfig.Environment` list). Do not duplicate upstream `RestartSec = 3`.
4. **Keep `globalTTL = 300`, `healthCheckTimeout = 300` & `small_model` unset in OpenCode:** Ensures idle models release RAM/iGPU power automatically and OpenCode does not thrash models for title generation. Never add an `/unload` OpenCode prompt command (it reloads the model to reply); use `local-ai --unload`.
5. **Keep `programs.nix-ld.enable = true`:** Removing it breaks CLI coding agents (`claude-code`, `codex`, `opencode`) and scientific Python wheels installed via `uv`.

## 4. NixOS 26.11 & Home Manager 26.11 API Invariants
Avoid reintroducing deprecated/removed options or packages:
- `pkgs.tuigreet` (NOT `pkgs.greetd.tuigreet`), and omit `--remember` unless `/var/cache/tuigreet` is provisioned for `greeter`.
- `pkgs.nerd-fonts.jetbrains-mono` and `pkgs.nerd-fonts.meslo-lg` (NOT `pkgs.nerdfonts`).
- `hardware.graphics` (NOT `hardware.opengl`).
- `pkgs.bind` (NOT `pkgs.dnsutils`) and `pkgs._7zz` (NOT `pkgs.p7zip` or invalid Nix identifier `pkgs.7zip`).
- `programs.git.settings.user.{name,email}` (NOT flat `userName`/`userEmail`).
- `programs.delta = { enable = true; enableGitIntegration = true; };` (NOT `programs.git.delta`).
- `programs.ssh = { enable = true; enableDefaultConfig = false; settings = ...; };` (NOT deprecated `matchBlocks`).
- Define Kitty colors directly inside `programs.kitty.settings` (do NOT use `programs.kitty.themeFile = "TokyoNight";`, which fails Home Manager's `checkKittyTheme` activation script when `kitty-themes` lacks that exact filename).
- `programs.zsh.initContent` with `lib.mkOrder 500` / `1500` (NOT `initExtra`), with `oh-my-zsh.theme = ""` + `pkgs.zsh-powerlevel10k` loaded via `programs.zsh.plugins` (and do NOT add `"fzf"` to `oh-my-zsh.plugins` since `programs.fzf.enableZshIntegration = true` already wires it cleanly).
- `services.mako.settings` (NOT flat color/font options) and `services.swayidle.events` as an attribute set.
- Inside Nix `'' ... ''` strings, escape shell/llama-swap variables as `''${PORT}` / `''${XDG_CACHE_HOME:-...}`.
- `services.journald.settings.Journal` (NOT removed `services.journald.extraConfig`).
- Do NOT set `boot.initrd.systemd.enable = true;` (scripted initrd was removed in NixOS 26.11; systemd initrd is always enabled).
- When `services.gnome.gnome-keyring.enable = true;` and `programs.ssh.startAgent = true;` are both used, explicitly set `services.gnome.gcr-ssh-agent.enable = false;` so the two SSH agents do not conflict.
- Keep `security.pam.services.swaylock = { };` — without it, `swaylock` cannot unlock!
- Keep Waybar `hwmon-path-abs` exact: `k10temp` ends in `/hwmon`, `nvme0` ends in `/nvme/nvme0` (no `/hwmon`).
- Use `programs.thunar = { enable = true; plugins = [ pkgs.thunar-archive-plugin ]; };` (top-level `pkgs.thunar-archive-plugin`, not deprecated `xfce.*`), and use `pkgs.gnome-power-manager` for `gnome-power-statistics`.
