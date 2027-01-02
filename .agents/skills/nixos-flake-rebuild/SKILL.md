---
name: nixos-flake-rebuild
description: >-
  Safely modifies, evaluates, debugs, diffs, and rebuilds the NixOS 26.11 flake
  configuration for hp255g9. Use this skill when editing flake.nix, hosts/, or
  modules/, adding/upgrading system packages, diagnosing Nix evaluation or build
  errors, auditing generation diffs, rolling back, or cleaning /nix/store.
---

# NixOS Flake Rebuild & Debugging

Follow this declarative, binary-cache-first workflow for any change to `~/nix`. Read [context/INVARIANTS_AND_GOTCHAS.md](../../../context/INVARIANTS_AND_GOTCHAS.md) before modifying core system modules, and consult [nixos-26-11-gotchas.md](./references/nixos-26-11-gotchas.md) for NixOS/Home Manager 26.11 API mappings and anti-patterns.

## Core Principles

- **Never apply imperative fixes** (`nix-env -i`, editing `/etc/*` directly, `sudo systemctl edit` for persistent changes). Express changes declaratively in `hosts/` or `modules/`.
- **Binary-cache-first & thermally safe:** Keep `nix.settings.cores = 4` and `max-jobs = 2`. Never pull uncached massive source builds (e.g., `texliveFull`, Docker Overleaf CE, ROCm). Verify package existence and cache hits before rebuilding.
- **Always validate before switching:** Never jump straight to `nixos-rebuild switch` without verifying evaluation first.

## Standard Workflow

1. **Search / verify packages or options first:**
   - Check package exists: `nix search nixpkgs <name>`
   - Inspect option type/default: `nix eval ~/nix#nixosConfigurations.hp255g9.options.<path>.type.description`
   - Check cache availability (tiny dry-run): `nix build --no-link --print-out-paths ~/nix#nixosConfigurations.hp255g9.pkgs.<pkg> --dry-run`
2. **Edit the right module** (map in [context/ARCHITECTURE_MAP.md](../../../context/ARCHITECTURE_MAP.md)):
   - Boot / network / user / SSH / firewall: `hosts/hp255g9/configuration.nix`
   - Disk / LUKS / Btrfs: `hosts/hp255g9/disko.nix` (use `linux-storage-btrfs-ssd` skill)
   - Kernel / APU / Wi-Fi / power: `modules/hardware-tuning.nix`
   - ZRAM / tmpfs / journald / sysctl / Nix GC: `modules/ssd-defense.nix`
   - Compositor / login / audio / fonts / portals: `modules/desktop-niri.nix`
   - `nix-ld` / `llama-swap` / Podman: `modules/ai-local.nix`
   - TeX / editors / dev toolchains: `modules/academic-dev.nix`
3. **Static evaluation (fast, zero mutations):**
   - Remember: Nix flakes ignore untracked files — run `git add -N <new-file>` for any newly created file before `nix eval`.
   ```bash
   nix eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath
   ```
   - On error, re-run with `--show-trace` to locate the exact module/line.
   - To inspect a single option value: `nix eval ~/nix#nixosConfigurations.hp255g9.config.<option.path>`
   - Interactive debugging: `nix repl --flake ~/nix#nixosConfigurations.hp255g9`
4. **Dry-activate (inspect service restarts without mutating):**
   ```bash
   sudo nixos-rebuild dry-activate --flake ~/nix#hp255g9
   ```
5. **Switch & verify runtime health:**
   ```bash
   rebuild        # alias: sudo nixos-rebuild switch --flake ~/nix#hp255g9
   sys-health
   ```
6. **Audit diffs or rollback if anything regresses:**
   - Compare package/version changes between generations (if `nvd` is run via `nix run nixpkgs#nvd`):
     `nix run nixpkgs#nvd -- diff /run/current-system /nix/var/nix/profiles/system-<N>-link`
   - Diagnose why two derivations differ:
     `nix run nixpkgs#nix-diff -- <old.drv> <new.drv>`
   - Immediate rollback: `sudo nixos-rebuild switch --rollback`
   - List generations: `sudo nix-env --list-generations --profile /nix/var/nix/profiles/system`

## Flake Updates & Disk Budget

- Update inputs cleanly: `cd ~/nix && nix flake update && nix eval .#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath`
- Never commit broken `flake.lock` updates; keep `configurationLimit = 5` and weekly GC (`--delete-older-than 7d`).
- Manual cleanup: `clean-nix` (`sudo nix-collect-garbage --delete-older-than 7d && nix store optimise`).
- Keep root SSD below **75%** usage (~60 GiB free headroom on the 256 GB Phison E13).

## Verification Checklist

- [ ] `nix eval` succeeds cleanly with zero unexpected errors.
- [ ] No new uncached large builds introduced.
- [ ] No invariant from `context/INVARIANTS_AND_GOTCHAS.md` violated.
- [ ] After `rebuild`, run `sys-health` and confirm critical services (`llama-swap`, `power-profiles-daemon`, `ryzenadj-limits.timer`) are healthy.
