---
name: systemd-linux-admin
description: >-
  Writes, hardens, configures, and debugs systemd system and user services,
  timers, tmpfiles rules, PAM/polkit, volatile journald logs, networking, SSH,
  permissions, and crashing Linux processes on NixOS. Use this skill when a
  service fails to start, when adding daemons or scheduled timers, diagnosing
  boot/resume issues, or troubleshooting Linux runtime errors.
---

# Systemd & Linux Administration (`hp255g9`)

Use declarative NixOS (`systemd.services.*`, `systemd.timers.*`, `systemd.tmpfiles.rules`) or Home Manager (`systemd.user.services.*`) definitions rather than imperative `systemctl edit` or `/etc/systemd/` changes.

## Critical Repo Invariants

- **Journald is volatile (RAM-only, `RuntimeMaxUse = "64M"`):** Logs do not persist across reboots unless temporarily switched to `Storage = "persistent"` in `modules/ssd-defense.nix`. Always inspect logs **before** rebooting when diagnosing a crash!
- **OOM / freeze protection:** `systemd.oomd.enable = false` (was active with zero monitored cgroups) and replaced by **`services.earlyoom`** (`freeMemThreshold = 8`, `freeSwapThreshold = 15`, `freeMemKillThreshold = 4`, `freeSwapKillThreshold = 10`, `--prefer '^(llama-server)$'`, protecting Niri/Waybar/Kitty/Zellij/sshd/`llama-swap`).
- **`llama-swap` guardrails & sleep safety:** `MemoryHigh = "9500M"`, `MemoryMax = "11500M"`, `OOMPolicy = "continue"`, `TimeoutStopSec = "20s"` (do not override upstream `RestartSec = 3`). `llama-swap-pre-sleep.service` (`Before=sleep.target`) unloads active models on suspend/lid-close.
- **Static user for Btrfs subvolume services:** `llama-swap` uses `DynamicUser = lib.mkForce false` because `/var/lib/llama-swap` is a dedicated Btrfs subvolume mountpoint (`/@models`). Do not re-enable `DynamicUser` on services backed by mountpoints or `tmpfiles` `+C` attributes.
- **Env var merging:** Set `systemd.services.<name>.environment = { ... };` (attrset), not `serviceConfig.Environment` list, so upstream module environment variables merge cleanly.
- **SSH agent conflict:** `services.gnome.gnome-keyring.enable = true` + `programs.ssh.startAgent = true` requires `services.gnome.gcr-ssh-agent.enable = false`.
- **PAM for screen locker:** Never remove `security.pam.services.swaylock = { };`.
- **Realtek Wi-Fi:** Module option changes to `rtw88_pci` require a **full power-off cold boot**, not a soft reboot.

## Writing Robust Units & Timers

- Prefer **systemd timers** over cron jobs (`OnBootSec`, `OnUnitActiveSec`, or `OnCalendar` with `Persistent = true` when appropriate).
- Use `systemd.services.<name>.serviceConfig`:
  - `Type = "oneshot"` for bounded helper jobs (like `ryzenadj-limits`).
  - `Restart = "on-failure"` + `RestartSec = 2` for user daemons (`waybar`, polkit agent).
  - Bind graphical user units to `PartOf = [ "graphical-session.target" ]`, `After = [ "graphical-session.target" ]`, and `WantedBy = [ "graphical-session.target" ]`.
  - Apply hardening (`NoNewPrivileges`, `ProtectSystem = "strict"`, `ReadWritePaths`) **only after verifying** it does not break device nodes (e.g., `/dev/dri/renderD128` needs `PrivateDevices = false` + `SupplementaryGroups = [ "render" "video" ]`) or mountpoints.
- Use `systemd.tmpfiles.rules` for directory creation, ownership, and Btrfs flags (`h /path - - - - +C`).

## Diagnostics Playbook

1. **Failed units (system & user):**
   ```bash
   systemctl --failed
   systemctl --user --failed
   ```
2. **Inspect a unit & its logs:**
   ```bash
   systemctl status <unit> --no-pager
   journalctl -u <unit> -n 80 --no-pager
   journalctl --user -u <unit> -n 80 --no-pager
   ```
3. **Timers & boot latency:**
   ```bash
   systemctl list-timers --all
   systemd-analyze blame | head -n 20
   ```
4. **Network, ports & permissions:**
   ```bash
   nmcli device status
   ss -tulpn | grep -E '8080|8081|22'
   lsof -i :8080
   ```
   Remember: `llama-swap` (`8080`) must stay loopback-only (`127.0.0.1`). OpenSSH (`22`) is open on the firewall with `PermitRootLogin = "no"`.
5. **Process & crash tracing:**
   - Resource hogs: `btop`, `htop`, `iotop-c`
   - Syscall / startup failures: `strace -f -e trace=openat,stat,connect <cmd>`
   - C/C++ crashes / deadlocks: `gdb` / `lldb` / `valgrind`
   - Missing shared libs for unpackaged binaries: check `programs.nix-ld.libraries` in `modules/ai-local.nix`.
6. **Verify generated unit file syntax:**
   ```bash
   systemctl cat <unit>
   systemd-analyze verify <path-to-unit>
   ```

## Verification Checklist

- [ ] Unit/timer defined declaratively (no manual `/etc/systemd` edits).
- [ ] `nix eval` succeeds before `rebuild`.
- [ ] After `rebuild`, `systemctl --failed` and `systemctl --user --failed` show zero unexpected failures.
- [ ] Confirm `ryzenadj-limits.timer`, `earlyoom`, `llama-swap`, and user units `waybar` / `quickshell` remain active when relevant.
