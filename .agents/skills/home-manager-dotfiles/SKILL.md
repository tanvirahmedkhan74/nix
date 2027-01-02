---
name: home-manager-dotfiles
description: >-
  Configures user-level programs, dotfiles, XDG configs, shell environments,
  terminals, editors, and user systemd services through Home Manager 26.11 in
  home/home.nix. Use this skill when editing Kitty, Zsh, Powerlevel10k, Zellij,
  Git, Delta, SSH, Mako, Fuzzel, Zathura, Zed, Sioyek, latexmk, or fixing Home
  Manager deprecation warnings and activation errors.
---

# Home Manager 26.11 Dotfiles Workflow

All user-level configuration for `tanvir` lives in `home/home.nix` (imported via `home-manager.nixosModules.home-manager` with `useGlobalPkgs = true`, `useUserPackages = true`, and `backupFileExtension = "hm-backup"`).

Consult [nixos-26-11-gotchas.md](../nixos-flake-rebuild/references/nixos-26-11-gotchas.md) for current 26.11 syntax before changing options.

## Key Rules for This Repo

- **No duplicate binaries across `systemPackages` and HM `programs.*`:** If a HM module installs a forked/custom package (e.g., `programs.swaylock.package = pkgs.swaylock-effects`), keep `modules/desktop-niri.nix` aligned so `/run/current-system/sw/bin/` and `/etc/profiles/per-user/tanvir/bin/` never drift or shadow each other.
- **Keep writable configs out of read-only Nix store symlinks** when an upstream tool expects to modify them (follow the `home.activation.seedP10kConfig` pattern: seed once with `install -m 644` only if `[ ! -e ... ]`).
- **Protect the DRAM-less SSD:** Keep `UV_LINK_MODE = "hardlink"`, `CCACHE_DIR = "/tmp/ccache"`, Zellij `session_serialization = false`, and `~/.latexmkrc` routing aux files to `/tmp/latexmk-aux`.
- **Escape shell variables inside Nix `'' ... ''` strings** as `''${VAR}` (e.g., `''${XDG_CACHE_HOME:-$HOME/.cache}`).
- **Avoid external theme name lookups that break activation:** Define Kitty colors directly inside `programs.kitty.settings` (do **not** use `programs.kitty.themeFile = "TokyoNight";`).

## Common Edit Patterns

### 1. Adding an XDG config file
Prefer `xdg.configFile."<app>/<file>".source = ./<app>/<file>;` for larger standalone configs (`niri/config.kdl`, `waybar/*`) and `.text = ...;` / `builtins.toJSON { ... }` for small structured configs (`zed/settings.json`, `sioyek/prefs_user.config`).

### 2. Inspecting a generated HM config before rebuilding
```bash
nix eval --raw ~/nix#nixosConfigurations.hp255g9.config.home-manager.users.tanvir.xdg.configFile.\"swaylock/config\".text
```
(Replace `swaylock/config` with any managed `xdg.configFile` key, or inspect `home.file`.)

### 3. Home Manager 26.11 syntax reminders
- `programs.git.settings.user.{name,email}` (not flat `userName`/`userEmail`).
- `programs.delta = { enable = true; enableGitIntegration = true; };` (not `programs.git.delta`).
- `programs.ssh = { enable = true; enableDefaultConfig = false; settings = ...; };` — HM 26.11 deprecates `matchBlocks` in favor of `programs.ssh.settings` with capitalized SSH option keys (`AddKeysToAgent`, `ServerAliveInterval`, `IdentityFile = [ ... ]`).
- `qt = { enable = true; platformTheme.name = "adwaita"; style.name = "adwaita-dark"; };` — themes Qt5/Qt6 apps (e.g., Sioyek) darkly without KDE bloat.
- `xdg.mimeApps.defaultApplications` pins PDFs to `org.gnome.Evince.desktop`, images to `imv.desktop`, and archives to `xarchiver.desktop`.
- `xdg.configFile."opencode/opencode.json"` wires OpenCode CLI to local `llama-swap` (`local/*` models, `small_model` intentionally unset).
- `xdg.configFile."quickshell/shell.qml"` and `systemd.user.services.quickshell` manage the Sequoia Control Center & Wallpaper Picker.
- `programs.fastfetch.enable = true;` + `xdg.configFile."fastfetch/config.jsonc"` draw a Sequoia-themed NixOS banner at `lib.mkOrder 400` in Zsh (before Powerlevel10k instant prompt so there is zero console-output warning).
- `home.activation.seedWallpapers` seeds writable `~/Pictures/Wallpapers/` (`sequoia-dark/aurora/ember/graphite.png`).
- `xdg.configFile."wlogout/style.css"` substitutes Nix-store icon paths (`${pkgs.wlogout}/share/wlogout/icons`).
- `programs.zsh.initContent` with `lib.mkOrder 500` / `1500` (not `initExtra`). Do not add `"fzf"` to `oh-my-zsh.plugins` while `programs.fzf.enableZshIntegration = true`.
- `services.mako.settings` (not flat color/font options).
- `services.swayidle.events` as an attribute set.
- `programs.swaylock.settings`: booleans render flag-only (`true`) or omit (`false`); colors are hex **without `#`** (`rrggbb` or `rrggbbaa`); pass floats like `fade-in = "0.25";` as strings.

### 4. Handling activation failures
- Check user service logs: `journalctl --user -u home-manager-tanvir.service -n 80`
- If an existing unmanaged dotfile blocks activation, inspect `*.hm-backup` or back it up manually before re-running `rebuild`.

## Verification Checklist

- [ ] Validate any generated config file content via `nix eval --raw`.
- [ ] Run `nix eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath` to catch HM type errors and deprecation warnings.
- [ ] Check desktop theme consistency against [sequoia-theme-tokens.md](../wayland-niri-ricing/references/sequoia-theme-tokens.md) if colors/fonts changed.
- [ ] After `rebuild`, confirm user units are active: `systemctl --user status waybar quickshell mako swayidle`.
