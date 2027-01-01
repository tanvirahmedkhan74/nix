# Lightweight, mostly-factory Wayland desktop built around Niri (~350-450 MB RAM)
# Zero heavy DE bloat; maximum RAM/CPU/iGPU headroom left for AI agents, LLMs & PhD work.
{ config, pkgs, lib, ... }:

{
  # 1. Native Niri scrollable-tiling compositor
  programs.niri.enable = true;

  # 2. Clean TUI login manager (zero GDM/SDDM RAM overhead)
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${lib.getExe pkgs.tuigreet} --time --asterisks --cmd niri-session";
        user = "greeter";
      };
    };
  };

  # 3. Wayland session essentials, portals (for Zoom/Meet screensharing) & polkit
  security.polkit.enable = true;
  security.pam.services.swaylock = { };
  services.gnome.gnome-keyring.enable = true;
  programs.dconf.enable = true;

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
    swaylock
    swayidle
    wl-clipboard
    cliphist
    brightnessctl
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
  ];
}
