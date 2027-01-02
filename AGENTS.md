# Agent & LLM Onboarding Guide (`~/nix`)

This repository is the declarative **NixOS 26.11 + Home Manager 26.11 + Disko** bare-metal workstation configuration for Tanvir Ahmed Khan's **HP 255 15.6" G9 Notebook PC** (`hp255g9`), engineered for AI coding agents, PhD research/writing, and local Vulkan HuggingFace LLM inference.

## Read First (Before Proposing or Making Changes)
1. [context/PROJECT_AIM.md](context/PROJECT_AIM.md) — User goals, workflow philosophy, and design priorities.
2. [context/HARDWARE_PROFILE.md](context/HARDWARE_PROFILE.md) — Live-measured specs, bottlenecks, SMART baseline, and sysfs sensor paths.
3. [context/INVARIANTS_AND_GOTCHAS.md](context/INVARIANTS_AND_GOTCHAS.md) — Non-negotiable constraints & NixOS 26.11 pitfalls **never to reintroduce**.
4. [context/ARCHITECTURE_MAP.md](context/ARCHITECTURE_MAP.md) — File map, safe extension recipes, and future hardware upgrade path.

## Quick Rules for Editing This Repo
- **Target platform:** NixOS `26.11` (`x86_64-linux`), Home Manager `release-26.11`, Disko `latest`, hostname `hp255g9`, user `tanvir`.
- **Respect the 3 hardware limits:** 256 GB DRAM-less NVMe (300 TBW), 15 W thin-chassis Ryzen 5 5625U (72%-health battery), 16 GB dual-channel UMA RAM + Vega 7 `gfx90c` iGPU.
- **Stay lightweight & binary-cached:** Avoid compiling large packages locally, avoid heavy DEs/Electron bloat, avoid `texliveFull` or Docker Overleaf CE, and keep Niri mostly factory.
- **Always validate before committing/rebuilding:**
  - Verify Nix evaluation: `nix flake check` or `nix eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath`
  - Verify Waybar JSON: `jq empty ~/nix/home/waybar/config.jsonc`
  - Verify Niri config: `niri validate -c ~/nix/home/niri/config.kdl`
  - Apply safely: `rebuild` (`sudo nixos-rebuild switch --flake ~/nix#hp255g9`)
  - Verify runtime health after rebuild: `sys-health`
  - Once verified and properly updated, commit and push changes to `origin main` so future setups stay up to date.

## Workspace Agent Skills (`.agents/skills/`)
Load the relevant skill on demand before working on its domain:
- `nixos-flake-rebuild` — NixOS modules, flake eval/dry-activate, diffs, rollbacks, 26.11 API mappings
- `home-manager-dotfiles` — Home Manager 26.11 user configs, XDG files, shell/editor tools
- `wayland-niri-ricing` — Niri, Waybar, Fuzzel, Mako, `swaylock-effects`, Sequoia Dark Glass palette
- `systemd-linux-admin` — Systemd units/timers, volatile journald, networking, permissions, tracing
- `linux-storage-btrfs-ssd` — Disko, LUKS2 TRIM, Btrfs compression/`+C`, ZRAM/tmpfs, NVMe SMART
- `amd-hardware-thermal-tuning` — Ryzen 5625U, `ryzenadj`, Vega 7 GTT/Vulkan, `rtw88` Wi-Fi, sensors
- `local-ai-llama-vulkan` — `llama-swap`, HuggingFace GGUFs, `nix-ld`, `install-ai-tools`, Podman
- `academic-nix-devshells` — Paper flake devShells, `direnv`, curated TeX Live, Tectonic, Typst, `tmpfs` builds
