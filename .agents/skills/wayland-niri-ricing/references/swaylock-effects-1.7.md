# Verified `swaylock-effects-1.7.0.0` Options Reference

Verified directly against `pkgs.swaylock-effects` (`1.7.0.0`) `--help` on NixOS 26.11. Do **not** assume options from `swaylock-effects-git` or `swaylock-plugin` exist in upstream `1.7.0.0`.

## Supported Options Used / Useful

- **Behavior:** `daemonize`, `ignore-empty-password`, `show-failed-attempts`, `hide-keyboard-layout`, `disable-caps-lock-text`, `indicator-caps-lock`, `no-unlock-indicator`
- **Background & Effects:** `color`, `image`, `scaling` (`stretch|fill|fit|center|tile|solid_color`), `screenshots`, `effect-blur <radius>x<times>`, `effect-vignette <base>:<factor>`, `fade-in <seconds>`
- **Grace Period:** `grace <seconds>`, `grace-no-mouse`, `grace-no-touch` (prefer passing via CLI only on `swayidle` idle timeouts — keep manual lock & `before-sleep` at `0`)
- **Clock & Font:** `clock`, `timestr <strftime>`, `datestr <strftime>`, `font <name>`, `font-size <size>` (leaving `font-size` unset lets clock/date/status auto-scale harmoniously with `indicator-radius`)
- **Indicator Geometry:** `indicator`, `indicator-idle-visible`, `indicator-radius`, `indicator-thickness`, `indicator-x-position`, `indicator-y-position`, `indicator-image <path>`
- **Colors (`rrggbb` or `rrggbbaa`, NO `#`):**
  - `inside-{,clear-,caps-lock-,ver-,wrong-}color`
  - `ring-{,clear-,caps-lock-,ver-,wrong-}color`
  - `line-{,clear-,caps-lock-,ver-,wrong-}color` (or `line-uses-inside` / `line-uses-ring`)
  - `key-hl-color`, `bs-hl-color`, `caps-lock-key-hl-color`, `caps-lock-bs-hl-color`, `separator-color`
  - `text-{,clear-,caps-lock-,ver-,wrong-}color`
  - `layout-{bg,border,text}-color`

## NOT Supported in Upstream `1.7.0.0` (Do NOT Use!)

- `text-ver`, `text-wrong`, `text-clear`, `text-caps-lock` (will fail config parsing!)
- `effect-tint` (does not exist in `swaylock-effects`)

## Quick Verification Command

Before modifying `programs.swaylock.settings`, confirm any new flag exists:
```bash
swaylock --help 2>&1 | grep -- "<option-name>"
```
And inspect the rendered Home Manager config:
```bash
nix eval --raw ~/nix#nixosConfigurations.hp255g9.config.home-manager.users.tanvir.xdg.configFile.\"swaylock/config\".text
```
