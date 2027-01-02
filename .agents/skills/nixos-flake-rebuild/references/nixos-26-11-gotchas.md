# NixOS 26.11 & Home Manager 26.11 API Mappings & Anti-Patterns

Quick lookup to avoid deprecated/removed options and common Nix hallucinations. Verified against `nixos-26.11` / `home-manager release-26.11`.

## Replaced / Renamed Packages & Options

| Never Use (Deprecated / Removed) | Use Instead |
| :--- | :--- |
| `pkgs.greetd.tuigreet` | `pkgs.tuigreet` (omit `--remember` unless `/var/cache/tuigreet` is provisioned for `greeter`) |
| `pkgs.nerdfonts` | `pkgs.nerd-fonts.jetbrains-mono`, `pkgs.nerd-fonts.meslo-lg` |
| `hardware.opengl` | `hardware.graphics` |
| `pkgs.dnsutils` | `pkgs.bind` |
| `pkgs.p7zip` / `pkgs.7zip` | `pkgs._7zz` |
| `amdgpu.gttsize=...` | `ttm.pages_limit=2621440` + `ttm.page_pool_size=2621440` |
| `boot.initrd.systemd.enable = true;` | Omit (scripted initrd removed in 26.11; systemd initrd is always on) |
| `services.journald.extraConfig` | `services.journald.settings.Journal` |
| `programs.git.userName` / `userEmail` | `programs.git.settings.user.{name,email}` |
| `programs.git.delta` | `programs.delta = { enable = true; enableGitIntegration = true; };` |
| `programs.ssh.matchBlocks` (deprecation warning) | `programs.ssh.settings` (with `enableDefaultConfig = false;`) |
| `programs.kitty.themeFile = "TokyoNight";` | Inline color definitions inside `programs.kitty.settings` |
| `programs.zsh.initExtra` | `programs.zsh.initContent` with `lib.mkOrder 500` / `1500` |
| `"fzf"` in `oh-my-zsh.plugins` | Omit when `programs.fzf.enableZshIntegration = true` |
| Flat `services.mako.{font,backgroundColor,...}` | `services.mako.settings` |
| List `services.swayidle.events` | Attribute set `services.swayidle.events` |
| `systemd.services.<name>.serviceConfig.Environment` list | `systemd.services.<name>.environment` attrset |

## Nix / NixOS Anti-Patterns to Avoid

1. **Unescaped shell/runtime variables in `'' ... ''`:** Always escape `${PORT}` or `${XDG_CACHE_HOME:-...}` as `''${PORT}` / `''${XDG_CACHE_HOME:-...}` inside Nix indented strings.
2. **Imperative mutations:** Never use `nix-env -i`, hand-edit `/etc/*`, or rely on mutable systemd overrides for permanent config.
3. **Filesystem-wide `nodatacow` on Btrfs:** Never place `"nodatacow"` in `disko.nix` `mountOptions`; use per-directory `+C` via `systemd.tmpfiles.rules`.
4. **Conflicting daemons:**
   - Never enable `services.tlp` while `services.power-profiles-daemon.enable = true`.
   - Never enable `services.thermald` on AMD.
   - Keep `services.gnome.gcr-ssh-agent.enable = false` when using both `gnome-keyring` and `programs.ssh.startAgent`.
5. **Duplicate `swaylock` packages:** When using `programs.swaylock.package = pkgs.swaylock-effects`, mirror `swaylock-effects` in `environment.systemPackages` (do not leave vanilla `pkgs.swaylock` installed).
6. **Uncached massive rebuilds:** Watch for `texliveFull`, ROCm, or EOL Firefox ESR dependencies (e.g., `zotero` on 26.11). Test with `nix build --dry-run` first.
7. **Forgetting `--show-trace` or rollback:** Always evaluate with `nix eval` before switching; keep `sudo nixos-rebuild switch --rollback` as the instant escape hatch.
