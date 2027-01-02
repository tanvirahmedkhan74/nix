# Lightweight, mostly-factory Wayland desktop built around Niri (~350-450 MB RAM)
# Zero heavy DE bloat; maximum RAM/CPU/iGPU headroom left for AI agents, LLMs & PhD work.
{ config, pkgs, lib, ... }:

let
  # Searchable, zero-bloat Quick Guide popup (Super + / or Super + F1 or right-click NixOS icon)
  quickGuide = pkgs.writeShellScriptBin "quick-guide" ''
    choice=$(${pkgs.fuzzel}/bin/fuzzel --dmenu \
      --prompt "  Quick Guide (type to filter)  " \
      --width 84 \
      --lines 19 \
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
[Util]  Super + Alt + L            Lock screen (swaylock)
[Util]  Super + /  or  Super + F1  Open this Quick Guide
[Util]  Super + Shift + /          Show Niri raw hotkey overlay
[Util]  Super + Shift + E          Quit Niri session
[Bar]   Right-click NixOS icon     Open this Quick Guide from Waybar
[Bar]   Scroll Brightness / Vol    Adjust screen backlight or volume (±5%)
[Bar]   Right-click Volume         Toggle audio mute
[Bar]   Click Coffee / Profile     Keep Awake toggle / Cycle power mode
[Bar]   Click Power icon (⏻)       Lock, Suspend, Reboot, Shut Down, Log Out
[Write] tex-watch main.tex         Live LaTeX loop (aux files stay in /tmp)
[Write] typ-watch main.typ         Live Typst loop (<20 ms preview)
[Write] lg                         Lazygit TUI (GitHub & Overleaf Git sync)
[Write] zj / zja                   Zellij / attach 'work' session
[AI]    curl 127.0.0.1:8080/v1/models   List local Vulkan models (llama-swap)
[AI]    local-ai aider --model openai/qwen2.5-coder-7b   Run Aider offline
[AI]    hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M   Run any HuggingFace GGUF (:8081)
[AI]    qwen3-4b | gemma3-4b | qwen3-8b | qwen2.5-coder-7b | embed   Model IDs
[Sys]   power-cool                 Silent profile (12 W / 75 °C cap)
[Sys]   power-work                 Daily default profile (18 W / 82 °C cap)
[Sys]   power-boost                Burst compile/LLM profile (25 W / 88 °C cap)
[Sys]   sys-health                 Check temps, ZRAM, 10G GTT & llama-swap
[Sys]   ssd-health                 Check Phison E13 NVMe SMART wear
[Sys]   amdgpu_top                 Live Vega 7 GPU / GTT monitor
[Sys]   rebuild                    Apply changes in ~/nix (nixos-rebuild switch)
[Sys]   clean-nix                  Prune >7d generations & deduplicate /nix/store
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
      *"tex-watch main.tex"*)           printf '%s' "tex-watch main.tex" | wl-copy && notify-send "Quick Guide" "Copied: tex-watch main.tex" ;;
      *"typ-watch main.typ"*)           printf '%s' "typ-watch main.typ" | wl-copy && notify-send "Quick Guide" "Copied: typ-watch main.typ" ;;
      *"Lazygit TUI"*)                  printf '%s' "lg" | wl-copy && notify-send "Quick Guide" "Copied: lg" ;;
      *"Zellij / attach"*)              printf '%s' "zja" | wl-copy && notify-send "Quick Guide" "Copied: zja" ;;
      *"List local Vulkan models"*)     printf '%s' "curl http://127.0.0.1:8080/v1/models" | wl-copy && notify-send "Quick Guide" "Copied model list command" ;;
      *"Run Aider offline"*)            printf '%s' "local-ai aider --model openai/qwen2.5-coder-7b" | wl-copy && notify-send "Quick Guide" "Copied Aider local command" ;;
      *"Run any HuggingFace GGUF"*)     printf '%s' "hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M" | wl-copy && notify-send "Quick Guide" "Copied hf-run command" ;;
      *"power-cool"*)                   printf '%s' "power-cool" | wl-copy && notify-send "Quick Guide" "Copied: power-cool" ;;
      *"power-work"*)                   printf '%s' "power-work" | wl-copy && notify-send "Quick Guide" "Copied: power-work" ;;
      *"power-boost"*)                  printf '%s' "power-boost" | wl-copy && notify-send "Quick Guide" "Copied: power-boost" ;;
      *"sys-health"*)                   printf '%s' "sys-health" | wl-copy && notify-send "Quick Guide" "Copied: sys-health" ;;
      *"ssd-health"*)                   printf '%s' "ssd-health" | wl-copy && notify-send "Quick Guide" "Copied: ssd-health" ;;
      *"amdgpu_top"*)                   printf '%s' "amdgpu_top" | wl-copy && notify-send "Quick Guide" "Copied: amdgpu_top" ;;
      *"rebuild"*)                      printf '%s' "rebuild" | wl-copy && notify-send "Quick Guide" "Copied: rebuild" ;;
      *"clean-nix"*)                    printf '%s' "clean-nix" | wl-copy && notify-send "Quick Guide" "Copied: clean-nix" ;;
    esac
  '';
in
{
  # 1. Native Niri scrollable-tiling compositor
  programs.niri.enable = true;

  # 2. Display manager (ReGreet GTK4 + Cage) is configured in modules/boot-and-login.nix

  # 3. Wayland session essentials, portals (for Zoom/Meet screensharing) & polkit
  security.polkit.enable = true;
  security.pam.services.swaylock = { };
  services.gnome.gnome-keyring.enable = true;
  programs.dconf.enable = true;

  # Ubuntu-like file manager support in Thunar (Trash, USB/MTP automount, SFTP/SMB/NFS shares)
  # (Skips tumbler to avoid pulling in ~178 MiB webkitgtk on the 256 GB SSD)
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
    swaybg              # Ultra-light static wallpaper daemon (~3 MB RAM)
    fuzzel
    mako
    swaylock-effects    # Drop-in swaylock fork with blur, vignette, clock & grace period
    swayidle
    wl-clipboard
    cliphist
    brightnessctl
    playerctl           # Media key support (play/pause/next/prev)
    libnotify
    networkmanagerapplet
    pavucontrol
    thunar
    yazi
    imv                 # Ultra-light native Wayland image/figure viewer
    e2fsprogs           # Provides lsattr / chattr to verify Btrfs +C NOCOW
    whitesur-gtk-theme
    whitesur-icon-theme
    apple-cursor
    quickGuide
  ];
}
