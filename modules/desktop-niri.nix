# Lightweight, mostly-factory Wayland desktop built around Niri (~350-450 MB RAM)
# Zero heavy DE bloat; maximum RAM/CPU/iGPU headroom left for AI agents, LLMs & PhD work.
{ config, pkgs, lib, ... }:

let
  # Searchable, zero-bloat Quick Guide popup (Super + / or Super + F1 or right-click NixOS icon)
  quickGuide = pkgs.writeShellScriptBin "quick-guide" ''
    choice=$(${pkgs.fuzzel}/bin/fuzzel --dmenu \
      --prompt "  Quick Guide (type to filter)  " \
      --width 86 \
      --lines 22 \
      --horizontal-pad 18 \
      --vertical-pad 14 <<'EOF'
[Apps]  Super + Space / D          App Launcher (Fuzzel)
[Apps]  Super + Enter / T          Open Kitty terminal (Zsh + p10k)
[Apps]  Super + Shift + Enter      Open Kitty inside Zellij multiplexer
[Apps]  Super + E                  Open Zed editor (local AI pre-wired)
[Apps]  Super + W                  Open Setzer (LaTeX editor + live PDF)
[Apps]  Super + P                  Open Sioyek (research PDF reader + Portals)
[Apps]  Super + B                  Open Firefox browser
[Apps]  Super + F                  Open Thunar file manager (PDFs -> Evince)
[Sys]   Super + C                  Control Center (QuickShell glass panel)
[Sys]   Super + I                  System Settings Hub (Fuzzel)
[Sys]   Super + Shift + W          Visual Wallpaper Picker (awww transitions)
[Sys]   Super + Alt + N            Toggle Night Light (wlsunset 3800K)
[Sys]   Super + X                  Full-screen Power Menu (wlogout)
[Sys]   Super + N                  Notification Center (history / DND / restore)
[Sys]   Super + Shift + N          Toggle Do Not Disturb (Mako)
[Nav]   Super + H / L (Arrows)     Scroll left / right across columns
[Nav]   Super + J / K (Arrows)     Focus window down / up in column
[Nav]   Super + Shift + H/J/K/L    Move column or window
[Nav]   Super + R                  Cycle column width (33% / 50% / 66% / 100%)
[Nav]   Super + M                  Maximize current column
[Nav]   Super + Shift + F          True fullscreen
[Nav]   Super + V                  Toggle floating window
[Nav]   Super + , / .              Stack into / expel from column
[Nav]   Super + O                  Toggle workspace Overview
[Nav]   Super + Q                  Close focused window
[WS]    Super + 1..5               Switch workspace (1 Code, 2 Write, 3 Read, 4 Web)
[WS]    Super + Shift + 1..5       Move column to workspace 1..5
[Util]  Super + Shift + V          Clipboard history picker (cliphist)
[Util]  Print / Ctrl+Print / Alt+Print   Screenshot area / full screen / window
[Util]  Shift + Print              Screenshot area & annotate (satty)
[Util]  Super + Alt + L            Lock screen (hyprlock)
[Util]  Super + /  or  Super + F1  Open this Quick Guide
[Util]  Super + Shift + /          Show Niri raw hotkey overlay
[Util]  Super + Shift + E          Quit Niri session
[Bar]   Click / Right-click 󰕮 icon Control Center / Visual Wallpaper Picker
[Bar]   Click Gear / Bell icons    System Settings / Notification Center
[Bar]   Right / Mid-click Bell     Toggle DND / Dismiss all notifications
[Bar]   Right-click NixOS icon     Open this Quick Guide from Waybar
[Bar]   Scroll Brightness / Vol    Adjust screen backlight or volume (±5%)
[Bar]   Right-click Volume         Toggle audio mute
[Bar]   Click Coffee / Profile     Keep Awake toggle / Cycle power mode
[Bar]   Click / Right-click ⏻      Quick Power Menu / Full-screen wlogout
[Write] tex-watch main.tex         Live LaTeX loop (aux files stay in /tmp)
[Write] typ-watch main.typ         Live Typst loop (<20 ms preview)
[Write] lg                         Lazygit TUI (GitHub & Overleaf Git sync)
[Write] zj / zja                   Zellij / attach 'work' session
[AI]    local-ai                   OpenCode local AI TUI (/models & / commands)
[AI]    local-ai --status          Show loaded/unloaded local Vulkan models
[AI]    local-ai --unload          Free active local model RAM/GTT immediately
[AI]    hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M   Run any HuggingFace GGUF (:8081)
[Sys]   power-cool / work / boost  Thermal profiles (12W / 18W / 25W)
[Sys]   sys-health / ssd-health    Temps, ZRAM, GTT, earlyoom & NVMe SMART
[Sys]   amdgpu_top                 Live Vega 7 GPU / GTT monitor
[Sys]   rebuild / clean-nix        Apply ~/nix changes / prune >7d generations
EOF
    ) || exit 0

    case "$choice" in
      *"App Launcher (Fuzzel)"*)        exec fuzzel ;;
      *"Open Kitty terminal"*)          exec kitty ;;
      *"Open Kitty inside Zellij"*)     exec kitty zellij ;;
      *"Open Zed editor"*)              exec zeditor ;;
      *"Open Setzer"*)                  exec setzer ;;
      *"Open Sioyek"*)                  exec sioyek ;;
      *"Open Firefox"*)                 exec firefox ;;
      *"Open Thunar"*)                  exec thunar ;;
      *"Control Center"*)               exec control-center ;;
      *"System Settings Hub"*)          exec system-settings ;;
      *"Visual Wallpaper Picker"*)      exec wallpaper-picker ;;
      *"Toggle Night Light"*)           exec nightlight-toggle ;;
      *"Full-screen Power Menu"*)       exec wlogout ;;
      *"Notification Center"*)          exec notification-center ;;
      *"Toggle Do Not Disturb"*)        exec ${pkgs.mako}/bin/makoctl mode -t do-not-disturb ;;
      *"Screenshot area & annotate"*)   exec screenshot-annotate ;;
      *"tex-watch main.tex"*)           printf '%s' "tex-watch main.tex" | wl-copy && notify-send "Quick Guide" "Copied: tex-watch main.tex" ;;
      *"typ-watch main.typ"*)           printf '%s' "typ-watch main.typ" | wl-copy && notify-send "Quick Guide" "Copied: typ-watch main.typ" ;;
      *"Lazygit TUI"*)                  printf '%s' "lg" | wl-copy && notify-send "Quick Guide" "Copied: lg" ;;
      *"Zellij / attach"*)              printf '%s' "zja" | wl-copy && notify-send "Quick Guide" "Copied: zja" ;;
      *"OpenCode local AI TUI"*)        exec kitty local-ai ;;
      *"Show loaded/unloaded"*)         exec kitty sh -c 'local-ai --status; read -p "Press Enter to close..."' ;;
      *"Free active local model"*)      local-ai --unload | xargs -r -I{} notify-send "Local AI" "{}" ;;
      *"Run any HuggingFace GGUF"*)     printf '%s' "hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M" | wl-copy && notify-send "Quick Guide" "Copied hf-run command" ;;
      *"amdgpu_top"*)                   exec kitty amdgpu_top ;;
      *"rebuild"*)                      printf '%s' "rebuild" | wl-copy && notify-send "Quick Guide" "Copied: rebuild" ;;
    esac
  '';

  # Zero-idle-RAM System Settings Hub (Fuzzel -> focused lightweight GTK/TUI tools)
  systemSettings = pkgs.writeShellScriptBin "system-settings" ''
    choice=$(${pkgs.fuzzel}/bin/fuzzel --dmenu \
      --prompt "  System Settings  " \
      --width 58 \
      --lines 20 \
      --horizontal-pad 18 \
      --vertical-pad 14 <<'EOF'
󰕮  Control Center (QuickShell)
󰸉  Wallpapers (Gallery & Transitions)
󰖔  Toggle Night Light (3800K / Daylight)
󰤨  Wi-Fi, Ethernet & VPN Editor
󰖩  Wi-Fi Quick Menu (nmtui)
󰂯  Bluetooth Devices
󰕾  Sound & Microphone Mixer
󰍹  Displays & Monitors
󰋊  Disk Usage Analyzer
󰆼  Disks, SMART & USB Flasher
󰉉  Terminal Disk Audit (ncdu)
󰻠  System Monitor (btop)
󰢮  GPU & GTT Monitor (amdgpu_top)
󰁹  Battery & Energy Statistics
󰌋  Passwords & Keyring (Seahorse)
  Power Profile: Cool (12 W / 75 °C)
  Power Profile: Work (18 W / 82 °C)
  Power Profile: Boost (25 W / 88 °C)
󰚩  Local AI Chat (OpenCode)
󰒋  Local AI Status
󰅖  Unload Local AI Model
󰏗  Firmware Updates Check
󰓅  System Health Report
󰆧  NVMe SSD SMART Health
󰃢  Clean Old Nix Generations
󰹑  Screenshot & Annotate
󰃉  Color Picker (Hex to Clipboard)
󰃬  Calculator (Qalculate)
󰍉  Search Files (Catfish)
󰄀  Camera Preview (Snapshot)
󰏘  GTK Theme Preview (nwg-look)
󰂚  Notification Center
⏻  Power Menu (wlogout)
EOF
    ) || exit 0

    case "$choice" in
      *"Control Center"*)           exec control-center ;;
      *"Wallpapers (Gallery"*)      exec wallpaper-picker ;;
      *"Toggle Night Light"*)       exec nightlight-toggle ;;
      *"Wi-Fi, Ethernet & VPN"*)    exec nm-connection-editor ;;
      *"Wi-Fi Quick Menu"*)         exec kitty nmtui ;;
      *"Bluetooth Devices"*)        exec blueman-manager ;;
      *"Sound & Microphone"*)       exec pavucontrol ;;
      *"Displays & Monitors"*)      exec wdisplays ;;
      *"Disk Usage Analyzer"*)      exec baobab ;;
      *"Disks, SMART & USB"*)       exec gnome-disks ;;
      *"Terminal Disk Audit"*)      exec kitty ncdu "$HOME" ;;
      *"System Monitor"*)           exec kitty btop ;;
      *"GPU & GTT Monitor"*)        exec kitty amdgpu_top ;;
      *"Battery & Energy"*)         exec gnome-power-statistics ;;
      *"Passwords & Keyring"*)      exec seahorse ;;
      *"Power Profile: Cool"*)      exec kitty sh -c 'power-cool; read -p "Press Enter to close..."' ;;
      *"Power Profile: Work"*)      exec kitty sh -c 'power-work; read -p "Press Enter to close..."' ;;
      *"Power Profile: Boost"*)     exec kitty sh -c 'power-boost; read -p "Press Enter to close..."' ;;
      *"Local AI Chat"*)            exec kitty local-ai ;;
      *"Local AI Status"*)          exec kitty sh -c 'local-ai --status; read -p "Press Enter to close..."' ;;
      *"Unload Local AI Model"*)    msg=$(local-ai --unload 2>&1 || true); notify-send "Local AI" "$msg" ;;
      *"Firmware Updates"*)         exec kitty sh -c 'fwupdmgr refresh; fwupdmgr get-updates; read -p "Press Enter to close..."' ;;
      *"System Health Report"*)     exec kitty sh -c 'sys-health; read -p "Press Enter to close..."' ;;
      *"NVMe SSD SMART"*)           exec kitty sh -c 'sudo nvme smart-log /dev/nvme0 | grep -E "percentage_used|data_units_written|temperature|unsafe_shutdowns"; read -p "Press Enter to close..."' ;;
      *"Clean Old Nix"*)            exec kitty sh -c 'sudo nix-collect-garbage --delete-older-than 7d && nix store optimise; read -p "Press Enter to close..."' ;;
      *"Screenshot & Annotate"*)    exec screenshot-annotate ;;
      *"Color Picker"*)             hex=$(niri msg pick-color 2>/dev/null | awk '/Hex:/ {print $2}'); [ -n "$hex" ] && printf '%s' "$hex" | wl-copy && notify-send "Color Picker" "Copied $hex" ;;
      *"Calculator"*)               exec qalculate-gtk ;;
      *"Search Files"*)             exec catfish ;;
      *"Camera Preview"*)           exec snapshot ;;
      *"GTK Theme Preview"*)        exec nwg-look ;;
      *"Notification Center"*)      exec notification-center ;;
      *"Power Menu (wlogout)"*)     exec wlogout ;;
    esac
  '';

  # Zero-idle-RAM Notification Center backed directly by Mako's built-in history & DND modes
  notificationCenter = pkgs.writeShellScriptBin "notification-center" ''
    dnd_label="󰂛  Enable Do Not Disturb"
    if ${pkgs.mako}/bin/makoctl mode 2>/dev/null | grep -qx 'do-not-disturb'; then
      dnd_label="󰂚  Disable Do Not Disturb (Currently ON)"
    fi

    history_lines=$(${pkgs.mako}/bin/makoctl history 2>/dev/null | awk '
      /^Notification [0-9]+:/ {
        if (title != "") print "󰵅  [" (app != "" ? app : "App") "] " title
        sub(/^Notification [0-9]+: /, "")
        title = $0
        app = ""
      }
      /^  App name: / {
        sub(/^  App name: /, "")
        app = $0
      }
      END {
        if (title != "") print "󰵅  [" (app != "" ? app : "App") "] " title
      }
    ')

    menu="$dnd_label
󰑐  Restore Last Dismissed
󰎟  Dismiss All Active"
    if [ -n "$history_lines" ]; then
      menu="$menu
--- Recent History ---
$history_lines"
    fi

    choice=$(printf '%s\n' "$menu" | ${pkgs.fuzzel}/bin/fuzzel --dmenu \
      --prompt "  Notifications  " \
      --width 66 \
      --lines 14 \
      --horizontal-pad 18 \
      --vertical-pad 14) || exit 0

    case "$choice" in
      *"Enable Do Not Disturb"*)
        ${pkgs.mako}/bin/makoctl mode -a do-not-disturb
        ;;
      *"Disable Do Not Disturb"*)
        ${pkgs.mako}/bin/makoctl mode -r do-not-disturb
        notify-send "Notifications" "Do Not Disturb disabled"
        ;;
      *"Restore Last Dismissed"*)
        ${pkgs.mako}/bin/makoctl restore
        ;;
      *"Dismiss All Active"*)
        ${pkgs.mako}/bin/makoctl dismiss --all
        ;;
      *"--- Recent History ---"*)
        exit 0
        ;;
      *)
        printf '%s' "$choice" | sed 's/^󰵅  //' | wl-copy
        notify-send "Notifications" "Copied notification text to clipboard"
        ;;
    esac
  '';

  # Waybar JSON status provider for Mako bell / DND / active popup count
  notifyStatus = pkgs.writeShellScriptBin "notify-status" ''
    dnd=0
    if ${pkgs.mako}/bin/makoctl mode 2>/dev/null | grep -qx 'do-not-disturb'; then
      dnd=1
    fi
    count=$(${pkgs.mako}/bin/makoctl list -j 2>/dev/null | ${pkgs.jq}/bin/jq -r '(.data[0] // []) | length' 2>/dev/null || echo 0)

    if [ "$dnd" -eq 1 ]; then
      printf '{"text":"󰂛","tooltip":"Do Not Disturb: ON\\nLeft-click: Notification Center (Super + N)\\nRight-click: Disable DND\\nMiddle-click: Dismiss all","class":"dnd"}\n'
    elif [ "$count" -gt 0 ]; then
      printf '{"text":"󰂞 %s","tooltip":"%s active notification(s)\\nLeft-click: Notification Center (Super + N)\\nRight-click: Enable DND\\nMiddle-click: Dismiss all","class":"active"}\n' "$count" "$count"
    else
      printf '{"text":"󰂚","tooltip":"Notifications: ON\\nLeft-click: Notification Center (Super + N)\\nRight-click: Enable DND\\nMiddle-click: Dismiss all","class":"idle"}\n'
    fi
  '';

  # Lightweight Mako progress-bar OSD helpers (0 MB idle RAM — replaces heavy OSD daemons)
  osdVol = pkgs.writeShellScriptBin "osd-vol" ''
    case "''${1:-}" in
      up)   wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+ ;;
      down) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;;
      mute) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    esac
    info=$(wpctl get-volume @DEFAULT_AUDIO_SINK@)
    pct=$(printf '%s' "$info" | awk '{printf "%d", $2 * 100 + 0.5}')
    if printf '%s' "$info" | grep -q 'MUTED'; then
      notify-send -t 1500 -h int:value:0 -h string:x-canonical-private-synchronous:osd-vol "Audio" "Muted"
    else
      notify-send -t 1500 -h int:value:"$pct" -h string:x-canonical-private-synchronous:osd-vol "Volume" "''${pct}%"
    fi
  '';

  osdBright = pkgs.writeShellScriptBin "osd-bright" ''
    case "''${1:-}" in
      up)   brightnessctl -q set 5%+ ;;
      down) brightnessctl -q set 5%- ;;
    esac
    pct=$(brightnessctl -m | cut -d, -f4 | tr -d '%')
    notify-send -t 1500 -h int:value:"$pct" -h string:x-canonical-private-synchronous:osd-bright "Brightness" "''${pct}%"
  '';

  # Area screenshot piped directly into satty for quick crop/arrow/blur annotation
  screenshotAnnotate = pkgs.writeShellScriptBin "screenshot-annotate" ''
    dir="$HOME/Pictures/Screenshots"
    mkdir -p "$dir"
    out="$dir/Screenshot-$(date +%Y-%m-%d-%H-%M-%S).png"
    geom=$(${pkgs.slurp}/bin/slurp) || exit 0
    ${pkgs.grim}/bin/grim -g "$geom" - | ${pkgs.satty}/bin/satty --filename - --output-filename "$out"
  '';

  # Smooth GPU-accelerated wallpaper switcher with persistence across reboots (awww)
  wallpaperApply = pkgs.writeShellScriptBin "wallpaper-apply" ''
    set -euo pipefail
    img="''${1:-}"
    if [ -z "$img" ] || [ ! -f "$img" ]; then
      echo "Usage: wallpaper-apply <path-to-image>" >&2
      exit 1
    fi
    mkdir -p "$HOME/.local/state"
    printf '%s\n' "$img" > "$HOME/.local/state/wallpaper"
    if ! pgrep -x awww-daemon >/dev/null 2>&1; then
      ${pkgs.awww}/bin/awww-daemon >/dev/null 2>&1 &
      sleep 0.4
    fi
    ${pkgs.awww}/bin/awww img "$img" \
      --transition-type grow \
      --transition-pos 0.5,0.5 \
      --transition-duration 0.6 \
      --transition-fps 60
    notify-send -t 2000 "Wallpaper" "Applied $(basename "$img")"
  '';

  # Restores persisted wallpaper cleanly on login (falls back to seeded sequoia-dark.png)
  wallpaperRestore = pkgs.writeShellScriptBin "wallpaper-restore" ''
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      if ${pkgs.awww}/bin/awww query >/dev/null 2>&1; then
        break
      fi
      sleep 0.2
    done
    img=""
    if [ -f "$HOME/.local/state/wallpaper" ]; then
      img=$(cat "$HOME/.local/state/wallpaper")
    fi
    if [ -z "$img" ] || [ ! -f "$img" ]; then
      img="$HOME/Pictures/Wallpapers/sequoia-dark.png"
    fi
    if [ -f "$img" ]; then
      ${pkgs.awww}/bin/awww img "$img" --transition-type fade --transition-duration 0.35
    fi
  '';

  # Opens QuickShell visual thumbnail gallery (falls back to Fuzzel text picker if qs stopped)
  wallpaperPicker = pkgs.writeShellScriptBin "wallpaper-picker" ''
    if ${pkgs.quickshell}/bin/qs ipc call wallpaperPicker toggle >/dev/null 2>&1; then
      exit 0
    fi
    list=$(find "$HOME/Pictures/Wallpapers" -maxdepth 1 -type f \
      \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) 2>/dev/null | sort)
    [ -n "$list" ] || { notify-send "Wallpapers" "No images found in ~/Pictures/Wallpapers"; exit 1; }
    while true; do
      choice=$(printf '%s\n' "$list" | sed "s|^$HOME/Pictures/Wallpapers/||" | ${pkgs.fuzzel}/bin/fuzzel --dmenu --prompt "  Wallpaper  " --width 52 --lines 12) || exit 0
      [ -n "$choice" ] || exit 0
      full="$HOME/Pictures/Wallpapers/$choice"
      [ -f "$full" ] || exit 0
      action=$(printf 'Apply Wallpaper\nPreview in Viewer\nPreview on Desktop\nBack\n' | ${pkgs.fuzzel}/bin/fuzzel --dmenu --prompt "  $choice  " --width 42 --lines 4) || exit 0
      case "$action" in
        "Apply Wallpaper")    exec wallpaper-apply "$full" ;;
        "Preview in Viewer")  ${pkgs.imv}/bin/imv "$full" ;;
        "Preview on Desktop") ${pkgs.awww}/bin/awww img "$full" --transition-type fade --transition-duration 0.35 ;;
        "Back")               continue ;;
        *)                    exit 0 ;;
      esac
    done
  '';

  # Opens QuickShell frosted Control Center (falls back to Fuzzel system-settings if qs stopped)
  controlCenter = pkgs.writeShellScriptBin "control-center" ''
    if ${pkgs.quickshell}/bin/qs ipc call controlCenter toggle >/dev/null 2>&1; then
      exit 0
    fi
    exec system-settings
  '';

  # Toggle Night Light blue-light filter (Dhaka coords: 23.81N, 90.41E — 3800K warm / 6500K day)
  nightlightToggle = pkgs.writeShellScriptBin "nightlight-toggle" ''
    if pgrep -x wlsunset >/dev/null 2>&1; then
      pkill -x wlsunset
      notify-send -t 2000 "Night Light" "Disabled (daylight 6500K)"
    else
      ${pkgs.wlsunset}/bin/wlsunset -l 23.81 -L 90.41 -t 3800 -T 6500 >/dev/null 2>&1 &
      notify-send -t 2000 "Night Light" "Enabled (auto warm 3800K for Asia/Dhaka)"
    fi
  '';

  # Lightweight lock-screen status helpers (called ONLY while hyprlock is active; 0% idle cost)
  lockStatus = pkgs.writeShellScriptBin "lock-status" ''
    bat_c=$(cat /sys/class/power_supply/BAT1/capacity 2>/dev/null || echo "")
    bat_s=$(cat /sys/class/power_supply/BAT1/status 2>/dev/null || echo "")
    if [ "$bat_s" = "Charging" ]; then
      bat_icon="󰂄"
    elif [ -n "$bat_c" ] && [ "$bat_c" -le 20 ]; then
      bat_icon="󰁺"
    else
      bat_icon="󰁹"
    fi
    wifi_state=$(nmcli -t -f TYPE,STATE dev 2>/dev/null | awk -F: '$1=="wifi"{print $2; exit}')
    if [ "$wifi_state" = "connected" ]; then
      net_icon="󰤨"
    else
      net_icon="󰤭"
    fi
    if [ -n "$bat_c" ]; then
      printf '%s   ·   %s  %s%%\n' "$net_icon" "$bat_icon" "$bat_c"
    else
      printf '%s\n' "$net_icon"
    fi
  '';

  lockMedia = pkgs.writeShellScriptBin "lock-media" ''
    status=$(${pkgs.playerctl}/bin/playerctl status 2>/dev/null || true)
    if [ "$status" = "Playing" ] || [ "$status" = "Paused" ]; then
      icon="󰎆"
      [ "$status" = "Paused" ] && icon="󰏤"
      info=$(${pkgs.playerctl}/bin/playerctl metadata --format '{{artist}}  —  {{title}}' 2>/dev/null | cut -c1-56 || true)
      if [ -n "$info" ]; then
        printf '%s  %s\n' "$icon" "$info"
      fi
    fi
  '';

  # Event-driven Waybar workspace state watcher (0% idle CPU, tmpfs-only, zero polling).
  # Active workspace shows index only; inactive occupied workspaces show "index:icon".
  waybarNiriWsWatch = pkgs.writers.writePython3Bin "waybar-niri-ws-watch" {
    doCheck = false;
  } ''
    import json
    import os
    import signal
    import subprocess
    import time

    ICON_RULES = (
        ("kitty", "\uf489"),
        ("firefox", "\U000f0239"),
        ("zed", "\U000f0a1e"),
        ("setzer", "\U000f0dc8"),
        ("sioyek", "\U000f0226"),
        ("evince", "\U000f0226"),
        ("zathura", "\U000f0226"),
        ("thunar", "\U000f024b"),
        ("obsidian", "\U000f14e7"),
        ("zotero", "\U000f00ba"),
        ("pavucontrol", "\U000f057e"),
        ("nm-connection-editor", "\U000f0928"),
        ("blueman", "\U000f00af"),
        ("imv", "\U000f02e9"),
        ("disk", "\U000f02ca"),
        ("baobab", "\U000f02ca"),
        ("qalculate", "\U000f00ec"),
        ("satty", "\U000f0e51"),
        ("snapshot", "\U000f0100"),
        ("seahorse", "\U000f030b"),
        ("catfish", "\U000f0349"),
        ("wdisplays", "\U000f0379"),
        ("xarchiver", "\U000f05c4"),
    )
    DEFAULT_ICON = "\uf2d0"
    MAX_SLOTS = 9
    RUNTIME_DIR = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    STATE_DIR = os.path.join(RUNTIME_DIR, "waybar-niri-ws")
    RELOAD_SIG = signal.SIGRTMIN + 8
    INTERESTING_EVENTS = (
        "WorkspacesChanged",
        "WorkspaceActivated",
        "WorkspaceUrgencyChanged",
        "WindowsChanged",
        "WindowOpenedOrChanged",
        "WindowClosed",
        "WindowFocusChanged",
        "WindowUrgencyChanged",
    )


    def find_waybar_pid():
        pid = os.getppid()
        for _ in range(8):
            if pid <= 1:
                break
            try:
                with open(f"/proc/{pid}/comm", "r", encoding="utf-8") as f:
                    if "waybar" in f.read():
                        return pid
                with open(f"/proc/{pid}/stat", "r", encoding="utf-8") as f:
                    stat = f.read()
                rest = stat[stat.rfind(")") + 2:].split()
                pid = int(rest[1])
            except Exception:
                break
        return None


    def app_icon(app_id):
        key = (app_id or "").lower()
        for needle, icon in ICON_RULES:
            if needle in key:
                return icon
        return DEFAULT_ICON


    def render_all(workspaces, windows):
        by_idx = {}
        for ws in sorted(workspaces, key=lambda w: w.get("idx", 0)):
            idx = ws.get("idx")
            if isinstance(idx, int) and 1 <= idx <= MAX_SLOTS:
                by_idx[idx] = ws

        wins_by_ws = {}
        for win in windows.values():
            ws_id = win.get("workspace_id")
            wins_by_ws.setdefault(ws_id, []).append(win)

        out = {}
        for slot in range(1, MAX_SLOTS + 1):
            ws = by_idx.get(slot)
            if ws is None:
                out[slot] = {"text": "", "class": "hidden", "tooltip": ""}
                continue

            ws_id = ws.get("id")
            ws_wins = wins_by_ws.get(ws_id, [])
            is_active = bool(ws.get("is_active") or ws.get("is_focused"))
            is_urgent = bool(ws.get("is_urgent")) or any(
                w.get("is_urgent") for w in ws_wins
            )

            if is_active:
                classes = ["active"]
                text = str(slot)
                tooltip = f"Workspace {slot} (current)"
            elif ws_wins:
                seen = []
                names = []
                for w in ws_wins:
                    aid = w.get("app_id") or "window"
                    ico = app_icon(aid)
                    if ico not in seen:
                        seen.append(ico)
                    if aid not in names:
                        names.append(aid)
                classes = ["occupied"]
                text = f"{slot}:{' '.join(seen)}"
                tooltip = f"Workspace {slot}: {', '.join(names)}"
            else:
                classes = ["empty"]
                text = str(slot)
                tooltip = f"Workspace {slot} (empty)"

            if is_urgent:
                classes.append("urgent")

            out[slot] = {"text": text, "class": classes, "tooltip": tooltip}
        return out


    def main():
        os.makedirs(STATE_DIR, exist_ok=True)
        waybar_pid = find_waybar_pid()
        workspaces = []
        windows = {}
        last_written = {}

        def sync():
            rendered = render_all(workspaces, windows)
            changed = False
            for slot, payload in rendered.items():
                encoded = json.dumps(payload, ensure_ascii=False)
                if last_written.get(slot) != encoded:
                    target = os.path.join(STATE_DIR, f"{slot}.json")
                    tmp = f"{target}.tmp"
                    with open(tmp, "w", encoding="utf-8") as f:
                        f.write(encoded)
                    os.replace(tmp, target)
                    last_written[slot] = encoded
                    changed = True
            if changed and waybar_pid:
                try:
                    os.kill(waybar_pid, RELOAD_SIG)
                except ProcessLookupError:
                    return False
            return True

        while True:
            proc = subprocess.Popen(
                ["${pkgs.niri}/bin/niri", "msg", "-j", "event-stream"],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                bufsize=1,
            )
            try:
                assert proc.stdout is not None
                for raw in proc.stdout:
                    raw = raw.strip()
                    if not raw:
                        continue
                    try:
                        evt = json.loads(raw)
                    except json.JSONDecodeError:
                        continue

                    updated = False
                    if "WorkspacesChanged" in evt:
                        workspaces = evt["WorkspacesChanged"].get("workspaces", [])
                        updated = True
                    elif "WorkspaceActivated" in evt:
                        act_id = evt["WorkspaceActivated"].get("id")
                        focused = evt["WorkspaceActivated"].get("focused", False)
                        target_out = None
                        for ws in workspaces:
                            if ws.get("id") == act_id:
                                target_out = ws.get("output")
                                break
                        for ws in workspaces:
                            if ws.get("output") == target_out:
                                ws["is_active"] = ws.get("id") == act_id
                            if focused:
                                ws["is_focused"] = ws.get("id") == act_id
                        updated = True
                    elif "WorkspaceUrgencyChanged" in evt:
                        data = evt["WorkspaceUrgencyChanged"]
                        for ws in workspaces:
                            if ws.get("id") == data.get("id"):
                                ws["is_urgent"] = bool(data.get("urgent"))
                        updated = True
                    elif "WindowsChanged" in evt:
                        windows = {
                            w["id"]: w
                            for w in evt["WindowsChanged"].get("windows", [])
                            if "id" in w
                        }
                        updated = True
                    elif "WindowOpenedOrChanged" in evt:
                        w = evt["WindowOpenedOrChanged"].get("window")
                        if w and "id" in w:
                            windows[w["id"]] = w
                            updated = True
                    elif "WindowClosed" in evt:
                        wid = evt["WindowClosed"].get("id")
                        if wid in windows:
                            del windows[wid]
                            updated = True
                    elif "WindowFocusChanged" in evt:
                        fid = evt["WindowFocusChanged"].get("id")
                        for wid, w in windows.items():
                            w["is_focused"] = wid == fid
                        updated = True
                    elif "WindowUrgencyChanged" in evt:
                        data = evt["WindowUrgencyChanged"]
                        wid = data.get("id")
                        if wid in windows:
                            windows[wid]["is_urgent"] = bool(data.get("urgent"))
                            updated = True

                    if updated and any(k in evt for k in INTERESTING_EVENTS):
                        if not sync():
                            return
            finally:
                proc.terminate()
                try:
                    proc.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    proc.kill()
            time.sleep(1)


    if __name__ == "__main__":
        main()
  '';

  waybarNiriWs = pkgs.writeShellScriptBin "waybar-niri-ws" ''
    slot="''${1:-1}"
    file="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/waybar-niri-ws/''${slot}.json"
    if [ -r "$file" ]; then
      cat "$file"
      printf '\n'
    else
      printf '{"text":"","class":"hidden"}\n'
    fi
  '';

  lockAi = pkgs.writeShellScriptBin "lock-ai" ''
    model=$(${pkgs.curl}/bin/curl -sf --max-time 1 http://127.0.0.1:8080/running 2>/dev/null \
      | ${pkgs.jq}/bin/jq -r '(.running[0].model // empty)' 2>/dev/null || true)
    if [ -n "$model" ]; then
      printf '󰚩  Local AI active: %s\n' "$model"
    fi
  '';
in
{
  # 1. Native Niri scrollable-tiling compositor
  programs.niri.enable = true;

  # 2. Display manager (ReGreet GTK4 + Cage) is configured in modules/boot-and-login.nix

  # 3. Wayland session essentials, portals (for Zoom/Meet screensharing) & polkit
  security.polkit.enable = true;
  security.pam.services.hyprlock = { };
  security.pam.services.swaylock = { };
  services.gnome.gnome-keyring.enable = true;
  programs.dconf.enable = true;

  # Ubuntu-like file manager support in Thunar (Trash, USB/MTP automount, SFTP/SMB/NFS shares,
  # plus right-click Extract Here / Compress via thunar-archive-plugin + xarchiver)
  # (Skips tumbler to avoid pulling in ~178 MiB webkitgtk on the 256 GB SSD)
  programs.thunar = {
    enable = true;
    plugins = [ pkgs.thunar-archive-plugin ];
  };
  services.gvfs.enable = true;
  services.udisks2.enable = true;

  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gnome
      xdg-desktop-portal-gtk
    ];
  };

  # Launch polkit authentication agent cleanly inside graphical sessions
  systemd.user.services.polkit-gnome-authentication-agent-1 = {
    description = "Polkit GNOME authentication agent";
    wantedBy = [ "graphical-session.target" ];
    wants = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 10;
    };
  };

  # 4. Audio (PipeWire + WirePlumber + RTKit)
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  # 5. Bluetooth (off on boot to save battery; 1-click toggle via blueman-applet)
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };
  services.blueman.enable = true;

  # 6. Native Wayland browser (profile automatically RAM-backed by services.psd)
  programs.firefox.enable = true;

  # 7. Crisp 1080p typography for academic PDFs, LaTeX, Typst, Kitty & Powerlevel10k
  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      nerd-fonts.jetbrains-mono
      nerd-fonts.meslo-lg  # Recommended font for Powerlevel10k glyphs & icons
      inter
      noto-fonts
      noto-fonts-color-emoji
      libertinus # Classic academic serif matching LaTeX/Typst papers
    ];
    fontconfig.defaultFonts = {
      monospace = [ "JetBrainsMono Nerd Font" "MesloLGS Nerd Font" ];
      sansSerif = [ "Inter" "Noto Sans" ];
      serif = [ "Libertinus Serif" "Noto Serif" ];
    };
  };

  # Wayland environment variables for crisp native rendering across Electron/GTK/Qt/Firefox
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    QT_QPA_PLATFORM = "wayland;xcb";
    GDK_BACKEND = "wayland,x11";
  };

  # Lightweight frictionless Wayland companion tools & macOS-inspired GTK/icon/cursor assets
  environment.systemPackages = with pkgs; [
    xwayland-satellite  # On-demand X11 app compatibility inside Niri
    waybar
    quickshell          # Lightweight Qt6/QML Control Center & Visual Wallpaper Picker
    awww                # Smooth GPU-accelerated Wayland wallpaper daemon (swww successor)
    swaybg              # Fallback static wallpaper tool
    wlsunset            # Lightweight Wayland Night Light (blue-light filter)
    wlogout             # Full-screen frosted session/power overlay
    nwg-look            # Interactive GTK3/4 theme previewer for power-user tweaking
    fuzzel
    mako
    hyprlock            # GPU-blurred Wayland lock screen matching Sequoia Liquid Glass
    swayidle
    wl-clipboard
    cliphist
    brightnessctl
    playerctl           # Media key support (play/pause/next/prev)
    libnotify
    networkmanagerapplet
    pavucontrol
    yazi
    imv                 # Ultra-light native Wayland image/figure viewer
    e2fsprogs           # Provides lsattr / chattr to verify Btrfs +C NOCOW
    # Standalone everyday desktop utilities (0 MB idle RAM — replaces GNOME/KDE bloat)
    baobab              # GTK4 Disk Usage Analyzer
    gnome-disk-utility  # Disks, partitions, LUKS, SMART health & USB ISO writer
    ncdu                # Fast terminal disk usage audit
    compsize            # True Btrfs zstd:1 compression breakdown
    xarchiver           # Lightweight GTK archive manager (used by thunar-archive-plugin)
    wdisplays           # Wayland multi-monitor layout GUI
    gnome-power-manager # Provides gnome-power-statistics (battery health/discharge graph)
    seahorse            # Passwords & gnome-keyring GUI
    qalculate-gtk       # Scientific/unit/math calculator
    satty               # Native Wayland screenshot annotation popup
    grim                # Wayland screenshot capture (piped to satty)
    slurp               # Wayland region selector (piped to grim)
    snapshot            # Minimal GTK4 webcam preview
    catfish             # On-demand GTK file search (zero background indexing)
    whitesur-gtk-theme
    whitesur-icon-theme
    apple-cursor
    quickGuide
    systemSettings
    notificationCenter
    notifyStatus
    osdVol
    osdBright
    screenshotAnnotate
    wallpaperApply
    wallpaperRestore
    wallpaperPicker
    controlCenter
    nightlightToggle
    lockStatus
    lockMedia
    lockAi
    waybarNiriWsWatch
    waybarNiriWs
  ];
}
