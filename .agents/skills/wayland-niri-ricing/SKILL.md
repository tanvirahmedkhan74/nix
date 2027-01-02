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
- Wallpapers: `home/niri/wallpaper.png` (default/boot) + `~/Pictures/Wallpapers/` (seeded declaratively; switched via `awww` + `wallpaper-picker` / `wallpaper-apply` / `wallpaper-restore`)
- QuickShell Control Center & Visual Wallpaper Picker: `home/quickshell/shell.qml` (Qt6/QML, `systemd.user.services.quickshell`, panels hidden + polling paused when closed)
- Power Overlay: `home/wlogout/layout`, `home/wlogout/style.css` (`Super + X`, Nix-store icon paths)
- Top bar modules / power actions: `home/waybar/config.jsonc`, `home/waybar/power_menu.xml`
- Top bar styling: `home/waybar/style.css`
- Fuzzel, Mako, `swaylock-effects`, `swayidle`, GTK/Qt/cursor, Kitty, Zathura, Sioyek, OpenCode: `home/home.nix`
- Boot/LUKS Plymouth & ReGreet login screen: `modules/boot-and-login.nix`
- `quick-guide`, `system-settings`, `notification-center`, `notify-status`, `osd-vol`, `osd-bright`, `screenshot-annotate`, `wallpaper-*`, `control-center`, `nightlight-toggle`, `programs.thunar` (`thunar-archive-plugin`), and standalone desktop utilities: `modules/desktop-niri.nix`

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
- **QuickShell (`home/quickshell/shell.qml`):** Keep polling timers bound to `running: root.controlCenterOpen` so idle CPU stays at 0%. Always test changes with `journalctl --user -u quickshell -n 40` and `qs ipc call controlCenter toggle`.
- **Wallpapers (`awww`):** Always use `wallpaper-apply <path>` (persists to `~/.local/state/wallpaper` and triggers smooth `grow` transition); `awww-daemon` + `wallpaper-restore` run at Niri startup.
- **Night Light (`wlsunset`):** Toggled via `nightlight-toggle` (`3800K` warm / `6500K` daylight, `Asia/Dhaka` coords `23.81N, 90.41E`).
- **Waybar:** Right-side utility pills include `custom/control-center` (`󰕮`), `custom/notifications` (polled via `notify-status`), `custom/settings` (`󰒓`), and `custom/power` (left-click menu, right-click `wlogout`).
- **Mako:** Configured with `max-history = 30`, `progress-color = "over #0a84ff"` (for `osd-vol`/`osd-bright`), `[mode=do-not-disturb]` (`invisible = 1`), and Niri `layer-rule` `block-out-from "screencast"`.
- **Qt5/Qt6 & GTK consistency:** `qt = { enable = true; platformTheme.name = "adwaita"; style.name = "adwaita-dark"; }` alongside `WhiteSur-Dark` / `WhiteSur-dark` / `macOS` (`pkgs.apple-cursor`, size `24`). Use `nwg-look` for interactive GTK previews.
- **Fuzzel:** `rrggbbaa` without `#` in `programs.fuzzel.settings.colors`.
- **Mako:** `#rrggbb[aa]` in `services.mako.settings`.
- **Kitty:** Define all colors inline in `programs.kitty.settings` (avoid `themeFile`).
- **Sioyek:** Normalized RGB floats (`0.0`–`1.0`, i.e., `channel / 255`).
- Keep Niri's memory footprint lean — avoid heavy blur compositors, Electron bars, background file indexers (`tracker`/`baloo`), or animated wallpaper daemons that drain the 72.3%-health battery.

## Verification Checklist

- [ ] `jq empty ~/nix/home/waybar/config.jsonc` passes.
- [ ] `niri validate -c ~/nix/home/niri/config.kdl` reports `config is valid`.
- [ ] Colors, fonts, radii, and opacity match [sequoia-theme-tokens.md](./references/sequoia-theme-tokens.md).
- [ ] Any `swaylock` change verified against [swaylock-effects-1.7.md](./references/swaylock-effects-1.7.md) or `swaylock --help`.
- [ ] `nix eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath` succeeds.
- [ ] If keybinds changed, `quickGuide` in `modules/desktop-niri.nix` is updated to match.
