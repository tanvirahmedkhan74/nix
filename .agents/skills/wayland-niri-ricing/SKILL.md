---
name: wayland-niri-ricing
description: >-
  Rices, styles, and configures the Niri scrollable-tiling Wayland desktop and
  companion tools (Waybar, Fuzzel, Mako, swaylock-effects, swayidle, swaybg,
  GTK/icon/cursor themes, Kitty, Zathura, Sioyek). Use this skill when changing
  visual themes, colors, fonts, spacing, animations, keybinds, window or layer
  rules, Waybar modules/CSS, or lock screen aesthetics.
---

# Wayland & Niri Ricing (`hp255g9`)

This workstation uses a **mostly-factory, lightweight Niri desktop (~350–450 MB RAM)** styled with a unified **macOS Sequoia Dark Glass** theme tuned for a **15.6" 1920×1080 @ 1.0x (~143 PPI)** panel (`eDP-1`) plus optional external `HDMI-A-1`.

Before editing any color, font, radius, or opacity, read [sequoia-theme-tokens.md](./references/sequoia-theme-tokens.md). When editing lock screen settings, read [swaylock-effects-1.7.md](./references/swaylock-effects-1.7.md) first so you never use unsupported flags.

## File Map

- Compositor layout, rules, keybinds, startup: `home/niri/config.kdl`
- Wallpaper: `home/niri/wallpaper.png` (loaded by `swaybg`)
- Top bar modules / power actions: `home/waybar/config.jsonc`, `home/waybar/power_menu.xml`
- Top bar styling: `home/waybar/style.css`
- Fuzzel, Mako, `swaylock-effects`, `swayidle`, GTK/cursor, Kitty, Zathura, Sioyek: `home/home.nix`
- `quick-guide` popup menu & system packages: `modules/desktop-niri.nix`

## Component Playbook

### 1. Niri (`home/niri/config.kdl`)
- **Validate every edit before finishing:**
  ```bash
  niri validate -c ~/nix/home/niri/config.kdl
  ```
- Use raw strings `r#"..."#` for regexes in `window-rule` / `layer-rule`, and `/-` to temporarily disable a KDL node.
- Discover exact live identifiers:
  - Window `app-id` and `title`: `niri msg pick-window`
  - Layer-shell namespaces (`waybar`, `mako`, `launcher`): `niri msg layers`
- Privacy tip: `block-out-from "screencast"` on `layer-rule { match namespace="mako"; ... }` prevents notifications from leaking during Zoom/Meet screen sharing.
- Keep hardware media/brightness keys marked `allow-when-locked=true`.
- Keep `default-column-width { proportion 0.5; }` and `geometry-corner-radius 12` unless explicitly asked to change ergonomics.
- When changing keybinds, also update the `quickGuide` script in `modules/desktop-niri.nix`.

### 2. Waybar (`home/waybar/config.jsonc` & `style.css`)
- **Always validate JSONC:** `jq empty ~/nix/home/waybar/config.jsonc` (note: strip `//` comments if ever added, or keep pure JSON as currently done).
- **Never switch `hwmon-path-abs` to `/sys/class/hwmon/hwmonN`!** Indices renumber across boots. Keep exact PCI paths:
  - CPU (`k10temp`): `/sys/devices/pci0000:00/0000:00:18.3/hwmon` (`temp1_input`)
  - NVMe (`nvme0`): `/sys/devices/pci0000:00/0000:00:02.3/0000:03:00.0/nvme/nvme0` (`temp2_input` — **no** `/hwmon` subdir!)
- Keep `custom/power` referencing `swaylock` without `-c <color>` so `~/.config/swaylock/config` stays the single source of truth.
- Reload Waybar after rebuild (or test): `systemctl --user restart waybar`.

### 3. Lock Screen (`swaylock-effects` + `swayidle`)
- Single source of truth: `programs.swaylock` in `home/home.nix` (`~/.config/swaylock/config`).
- **Always verify flags against the actual binary** in nixpkgs (`swaylock --help`) — `swaylock-effects-1.7.0.0` does **not** support `text-ver`, `text-wrong`, `text-clear`, `text-caps-lock`, or `effect-tint`.
- Pass `--grace 5 --grace-no-mouse` **only** on `swayidle`'s idle timeout (never on manual `Mod+Alt+L`, Waybar power menu, or `before-sleep`).
- Keep `--fade-in 0` on `before-sleep` and `after-resume = "${pkgs.niri}/bin/niri msg action power-on-monitors";` to prevent suspend/wake flashes.
- Keep `security.pam.services.swaylock = { };` in `modules/desktop-niri.nix`.

### 4. Launcher, Notifications, Terminal & PDF Viewers
- **Fuzzel:** `rrggbbaa` without `#` in `programs.fuzzel.settings.colors`.
- **Mako:** `#rrggbb[aa]` in `services.mako.settings`.
- **Kitty:** Define all colors inline in `programs.kitty.settings` (avoid `themeFile`).
- **Sioyek:** Normalized RGB floats (`0.0`–`1.0`, i.e., `channel / 255`).
- **GTK / Icons / Cursor:** `WhiteSur-Dark` / `WhiteSur-dark` / `macOS` (`pkgs.apple-cursor`, size `24`).
- Keep Niri's memory footprint lean — avoid heavy blur compositors, Electron bars, or animated wallpaper daemons that drain the 72.3%-health battery.

## Verification Checklist

- [ ] `jq empty ~/nix/home/waybar/config.jsonc` passes.
- [ ] `niri validate -c ~/nix/home/niri/config.kdl` reports `config is valid`.
- [ ] Colors, fonts, radii, and opacity match [sequoia-theme-tokens.md](./references/sequoia-theme-tokens.md).
- [ ] Any `swaylock` change verified against [swaylock-effects-1.7.md](./references/swaylock-effects-1.7.md) or `swaylock --help`.
- [ ] `nix eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath` succeeds.
- [ ] If keybinds changed, `quickGuide` in `modules/desktop-niri.nix` is updated to match.
