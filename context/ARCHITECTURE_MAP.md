# Repository Architecture & Extension Guide

## File Map
```text
~/nix/
├── AGENTS.md                       # Root entry point auto-read by AI coding agents
├── README.md                       # Step-by-step Ventoy GPT bare-metal install & daily cheat sheet
├── HARDWARE_BLUEPRINT.md           # Full initial hardware review & OS design rationale
├── flake.nix                       # Inputs (nixos-26.11, home-manager 26.11, disko) + userConfig
├── context/                        # Structured LLM/session continuity docs (this folder)
│   ├── PROJECT_AIM.md
│   ├── HARDWARE_PROFILE.md
│   ├── INVARIANTS_AND_GOTCHAS.md
│   └── ARCHITECTURE_MAP.md
├── hosts/hp255g9/
│   ├── disko.nix                   # GPT + 1G ESP + LUKS2 (allowDiscards) + Btrfs zstd:1 subvolumes
│   ├── hardware.nix                # Initrd modules (nvme, aesni_intel, amdgpu, kvm-amd) & microcode
│   └── configuration.nix           # Bootloader, NetworkManager, locale, user account, imports
├── modules/
│   ├── boot-and-login.nix          # Silent boot, custom Sequoia Plymouth LUKS2 theme, ReGreet GTK4 login
│   ├── hardware-tuning.nix         # amd_pstate, 10 GiB GTT, amdgpu.gpu_recovery=1, rtw88 Wi-Fi, PPD, ryzenadj + helper scripts
│   ├── ssd-defense.nix             # ZRAM 75%, tmpfs /tmp, journald, psd, earlyoom, sysrq=244, sysctl, fstrim, nix GC/cores
│   ├── desktop-niri.nix            # Niri, QuickShell/awww/wlsunset/wlogout, Thunar+archive plugin, standalone utilities, Quick Guide/Settings/Notifications/OSD helpers
│   ├── ai-local.nix                # nix-ld, llama-swap + llama-cpp-vulkan (bounded cache/timeout/cgroup/pre-sleep), local-ai/hf-run, Podman
│   └── academic-dev.nix            # Curated TeX Live, Tectonic, Typst, Setzer, Sioyek, Zed, Kitty, Python/C dev stack
├── home/
│   ├── home.nix                    # Home Manager: Kitty, Zsh+OMZ+p10k, Zellij, Git+Delta, SSH, Qt+GTK, OpenCode, latexmk, Zathura, Zed, Sioyek, seeded wallpapers
│   ├── niri/config.kdl             # Factory-clean Niri layout, awww startup, screencast privacy & keybinds for 1920x1080 eDP-1
│   ├── quickshell/shell.qml        # Sequoia Dark Glass Control Center & Visual Wallpaper Picker (0% idle polling)
│   ├── wlogout/{layout,style.css}  # Full-screen frosted session/power overlay
│   └── waybar/{config.jsonc,style.css} # Top bar with live temps, power, control center, notifications & settings pills
└── templates/paper/                # Reproducible per-paper Nix devShell (flake.nix, .envrc, Makefile, .gitignore)
```

## Safe Recipes for Future Changes

### 1. Adding a New Local HuggingFace GGUF Model
Edit `modules/ai-local.nix` → `services.llama-swap.settings.models`:
- Pick a `Q4_K_M` or `IQ4_XS` quant under **~6 GB** (for 16 GB RAM).
- Always verify the exact HuggingFace repo ID before adding.
- Keep `${commonChatFlags}` (`-ngl 99 --ctx-size 16384 -np 1 -fa on -ctk q8_0 -ctv q8_0 --cache-ram 512 --ctx-checkpoints 4 --timeout 180 --jinja`) and `''${PORT}` escaping.
- Mirror chat model IDs in `xdg.configFile."zed/settings.json"` and `xdg.configFile."opencode/opencode.json"` inside `home/home.nix`.
- Apply with `rebuild` and test via `local-ai --status` + `amdgpu_top`.

### 2. Adding Missing LaTeX Packages (Without Installing `texliveFull`)
- **For a single paper:** Add the package to that paper's local `flake.nix` (`templates/paper/flake.nix`) or compile with `tectonic`.
- **System-wide:** Add the lowercase CTAN package name to `academicTex` in `modules/academic-dev.nix` (verify attribute exists via `nix search nixpkgs texlivePackages.<name>`), then `rebuild`.

### 3. Updating CLI Coding Agents & Python AI Tools
- Run `install-ai-tools` (updates `claude-code`, `codex`, `gemini-cli`, `opencode`, `aider-chat`, `docling`, `pymupdf4llm` in seconds without touching `nixos-rebuild`).

### 4. Upgrading Channels or Hardware Later
- **NixOS Flake Input Update:** `cd ~/nix && nix flake update && rebuild` (wait for binary cache; never trigger massive local source builds).
- **If SSD is upgraded to 1 TB DRAM-cached NVMe:** Update `device` in `hosts/hp255g9/disko.nix` if needed; can relax `configurationLimit` to 10 and keep more local GGUF models.
- **If RAM is upgraded to 32 GB (2×16 GB DDR4-3200):**
  - Raise `ttm.pages_limit` & `ttm.page_pool_size` in `modules/hardware-tuning.nix` to `5767168` (**22 GiB GTT** = `22 * 262144`) or `6291456` (**24 GiB**).
  - Raise `boot.tmp.tmpfsSize` to `"8G"` in `modules/ssd-defense.nix`.
  - Add 14B–20B local models (e.g. `Qwen3-14B` / `gpt-oss-20b`) to `modules/ai-local.nix`.

## Standard Verification Protocol After Any Edit
```bash
cd ~/nix
jq empty home/waybar/config.jsonc
nix flake check --no-build   # or: nix eval .#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath
rebuild                      # sudo nixos-rebuild switch --flake ~/nix#hp255g9
sys-health                   # Verify temps, ZRAM, 10240 MiB GTT, and llama-swap active
```
