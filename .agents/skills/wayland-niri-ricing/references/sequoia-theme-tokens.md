# macOS Sequoia Dark Glass — Theme Tokens (`hp255g9`)

Single source of truth for visual consistency across Niri, Waybar, Fuzzel, Mako, `swaylock-effects`, Kitty, Zathura, and Sioyek.

## Typography & Assets

- **UI / Bar / Launcher / Notifications / Lock Screen:** `Inter`
- **Monospace / Terminal / Code / Bar Icons:** `JetBrainsMono Nerd Font` (fallback: `MesloLGS Nerd Font`)
- **Serif (academic fallback):** `Libertinus Serif`
- **GTK Theme:** `WhiteSur-Dark` (`pkgs.whitesur-gtk-theme`, `color-scheme = "prefer-dark"`)
- **Icon Theme:** `WhiteSur-dark` (`pkgs.whitesur-icon-theme`)
- **Cursor Theme:** `macOS` (`pkgs.apple-cursor`, size `24`)
- **Display Target:** `1920x1080@60.000`, `scale = 1.0` (~143 PPI, 15.6")
- **Corner Radii:** Niri windows `12px`, Fuzzel `14px`, Mako `12px`, Waybar tooltips/menus `10px`, Waybar pills `7px`

## Color Palette & Per-App Format Conversions

| Role | Hex (`#rrggbb`) | Waybar / CSS (`rgba`) | Swaylock / Fuzzel (no `#`) | Sioyek (`0.0–1.0` RGB) |
| :--- | :--- | :--- | :--- | :--- |
| Deep Background | `#141418` | `rgba(20, 20, 24, 1.0)` | `141418` | `0.078 0.078 0.094` |
| Terminal / PDF Base | `#16161a` | `rgba(22, 22, 26, 0.92)` | `16161a` | `0.086 0.086 0.102` |
| Bar Glass Surface | `#18181c` | `rgba(24, 24, 28, 0.78)` | `18181cc7` | — |
| Surface / Popup | `#1c1c1e` | `rgba(28, 28, 30, 0.95)` | `1c1c1ef2` / `1c1c1eb8` | `0.110 0.110 0.118` |
| Hairline Border | `#ffffff` (15–22%) | `rgba(255, 255, 255, 0.14)` | `ffffff26` / `ffffff38` | — |
| Primary Text | `#f2f2f7` | `#f2f2f7` | `f2f2f7` | `0.949 0.949 0.969` |
| Secondary Text | `#e5e5ea` | `#e5e5ea` | `e5e5ea` | `0.898 0.898 0.918` |
| Muted Text | `#98989d` | `#98989d` | `98989d` | — |
| Sequoia Blue (Active / Focus / Verify) | `#0a84ff` | `#0a84ff` | `0a84ff` | `0.039 0.518 1.000` |
| Sequoia Cyan (Cursor / Key HL / Clear) | `#64d2ff` | `#64d2ff` | `64d2ff` | `0.392 0.824 1.000` |
| Purple | `#bf5af2` | `#bf5af2` | `bf5af2` | — |
| Green (Power-Saver / Success) | `#30d158` | `#30d158` | `30d158` | — |
| Orange (Perf / Backspace HL / Caffeine) | `#ff9f0a` | `#ff9f0a` | `ff9f0a` | — |
| Amber / Yellow (Warning / Caps Lock) | `#ffd60a` / `#ffe66d` | `#ffd60a` | `ffd60a` / `ffe66d` | — |
| Red (Urgent / Wrong / Critical) | `#ff453a` / `#ff9f9a` | `#ff453a` / `#ff9f9a` | `ff453a` / `ff9f9a` | — |

## Format Gotchas

- **Swaylock:** Strictly `rrggbb` or `rrggbbaa` **without** leading `#`.
- **Fuzzel:** Strictly `rrggbbaa` **without** leading `#` (always 8 digits).
- **Mako:** Standard `#rrggbb` or `#rrggbbaa`.
- **Niri KDL:** `#rrggbb` or `#rrggbbaa` inside quotes.
- **Sioyek:** Space-separated floats `r g b` in `[0.0, 1.0]`.
- **Wallpaper:** `home/niri/wallpaper.png` (deep dark blue/indigo/violet glow matching Sequoia Blue + Purple accents).
