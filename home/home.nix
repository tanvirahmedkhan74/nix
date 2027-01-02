{ config, pkgs, lib, userConfig, ... }:

let
  pillowPy = pkgs.python3.withPackages (ps: [ ps.pillow ]);

  # Deterministic dark Sequoia-matched 1920x1080 wallpaper pack (zero internet download)
  sequoiaWallpapers = pkgs.runCommand "sequoia-wallpapers" { nativeBuildInputs = [ pillowPy ]; } ''
    mkdir -p "$out"
    python3 - <<'PY'
    import math, os, random
    from PIL import Image

    out = os.environ["out"]
    w, h = 1920, 1080

    def make_glow(filename, base, blobs):
        # Compute at half-res then bicubic upscale for silky anti-banded gradients
        sw, sh = 480, 270
        img = Image.new("RGB", (sw, sh), base)
        px = img.load()
        rng = random.Random(42)
        for y in range(sh):
            ny = y / sh
            for x in range(sw):
                nx = x / sw
                r, g, b = float(base[0]), float(base[1]), float(base[2])
                for cx, cy, rx, ry, col, strength in blobs:
                    d2 = ((nx - cx) / rx) ** 2 + ((ny - cy) / ry) ** 2
                    a = math.exp(-d2 * 1.45) * strength
                    r += (col[0] - r) * a
                    g += (col[1] - g) * a
                    b += (col[2] - b) * a
                n = rng.uniform(-1.0, 1.0)
                px[x, y] = (
                    max(0, min(255, int(r + n))),
                    max(0, min(255, int(g + n))),
                    max(0, min(255, int(b + n))),
                )
        img.resize((w, h), Image.Resampling.BICUBIC).save(f"{out}/{filename}", "PNG", optimize=True)

    make_glow("sequoia-aurora.png", (14, 18, 26), [
        (0.28, 0.36, 0.38, 0.36, (10, 132, 255), 0.58),
        (0.72, 0.52, 0.42, 0.34, (48, 209, 88), 0.34),
        (0.55, 0.25, 0.35, 0.28, (100, 210, 255), 0.42),
    ])
    make_glow("sequoia-ember.png", (18, 14, 24), [
        (0.30, 0.58, 0.42, 0.38, (191, 90, 242), 0.52),
        (0.72, 0.38, 0.40, 0.34, (255, 110, 74), 0.42),
        (0.52, 0.72, 0.36, 0.26, (10, 132, 255), 0.28),
    ])
    make_glow("sequoia-graphite.png", (18, 18, 22), [
        (0.50, 0.30, 0.55, 0.42, (58, 66, 86), 0.55),
        (0.24, 0.75, 0.38, 0.30, (40, 48, 64), 0.42),
        (0.80, 0.68, 0.32, 0.28, (10, 132, 255), 0.22),
    ])
    PY
  '';
in
{
  home.username = userConfig.username;
  home.homeDirectory = "/home/${userConfig.username}";
  home.stateVersion = "26.11";

  # Add ~/.local/bin (uv tools) and ~/.local/npm-global/bin (coding agents) to PATH
  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.local/npm-global/bin"
  ];

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "zeditor";
    NPM_CONFIG_PREFIX = "$HOME/.local/npm-global";
    UV_LINK_MODE = "hardlink"; # Zero-duplication Python environments on Btrfs
    CCACHE_DIR = "/tmp/ccache"; # Keep C/C++ ccache in tmpfs to protect the DRAM-less SSD
    SNACKS_SQLITE3_PATH = "${pkgs.sqlite.out}/lib/libsqlite3.so"; # Real SQLite3 frecency for LazyVim Snacks.picker
  };

  # ---------------------------------------------------------------------------
  # 1. NIRI, WAYBAR, QUICKSHELL, WLOGOUT & MACOS-INSPIRED GTK / QT / ICON THEME
  # ---------------------------------------------------------------------------
  xdg.configFile."niri/config.kdl".source = ./niri/config.kdl;
  xdg.configFile."niri/wallpaper.png".source = ./niri/wallpaper.png;
  xdg.configFile."waybar/config.jsonc".source = ./waybar/config.jsonc;
  xdg.configFile."waybar/style.css".source = ./waybar/style.css;
  xdg.configFile."waybar/power_menu.xml".source = ./waybar/power_menu.xml;
  xdg.configFile."quickshell/shell.qml".source = ./quickshell/shell.qml;
  xdg.configFile."fastfetch/config.jsonc".source = ./fastfetch/config.jsonc;
  xdg.configFile."wlogout/layout".source = ./wlogout/layout;
  xdg.configFile."wlogout/style.css".text =
    builtins.replaceStrings [ "/run/current-system/sw/share/wlogout/icons" ] [ "${pkgs.wlogout}/share/wlogout/icons" ] (builtins.readFile ./wlogout/style.css);

  # Seed ~/Pictures/Wallpapers (writable so user can add/remove any PNG/JPG/WebP)
  home.activation.seedWallpapers = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "$HOME/Pictures/Wallpapers"
    if [ ! -e "$HOME/Pictures/Wallpapers/sequoia-dark.png" ]; then
      install -m 644 ${./niri/wallpaper.png} "$HOME/Pictures/Wallpapers/sequoia-dark.png"
    fi
    for f in ${sequoiaWallpapers}/*.png; do
      dest="$HOME/Pictures/Wallpapers/$(basename "$f")"
      if [ ! -e "$dest" ]; then
        install -m 644 "$f" "$dest"
      fi
    done
  '';

  # Match Qt5/Qt6 apps (e.g. Sioyek, Qt dialogs) to the dark Sequoia desktop aesthetic
  qt = {
    enable = true;
    platformTheme.name = "adwaita";
    style.name = "adwaita-dark";
  };

  gtk = {
    enable = true;
    theme = {
      name = "WhiteSur-Dark";
      package = pkgs.whitesur-gtk-theme;
    };
    iconTheme = {
      name = "WhiteSur-dark";
      package = pkgs.whitesur-icon-theme;
    };
    font = {
      name = "Inter";
      size = 10.5;
    };
    gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
  };

  home.pointerCursor = {
    enable = true;
    name = "macOS";
    package = pkgs.apple-cursor;
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  # Standard distro user directories with WhiteSur-dark emblem icons in Thunar / GTK file pickers
  xdg.userDirs = {
    enable = true;
    createDirectories = true;

    desktop = "${config.home.homeDirectory}/Desktop";
    documents = "${config.home.homeDirectory}/Documents";
    download = "${config.home.homeDirectory}/Downloads";
    music = "${config.home.homeDirectory}/Music";
    pictures = "${config.home.homeDirectory}/Pictures";
    projects = "${config.home.homeDirectory}/Projects";
    publicShare = "${config.home.homeDirectory}/Public";
    templates = "${config.home.homeDirectory}/Templates";
    videos = "${config.home.homeDirectory}/Videos";

    # Matches Niri's screenshot-path in home/niri/config.kdl
    extraConfig = {
      SCREENSHOTS = "${config.home.homeDirectory}/Pictures/Screenshots";
    };
  };

  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
    };
  };

  # Waybar & QuickShell as clean systemd user services bound to Niri's graphical-session.target
  systemd.user.services.waybar = {
    Unit = {
      Description = "Lightweight Wayland status bar for Niri";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.waybar}/bin/waybar";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.quickshell = {
    Unit = {
      Description = "QuickShell Sequoia Control Center & Wallpaper Picker";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.quickshell}/bin/qs";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # ---------------------------------------------------------------------------
  # 2. LAUNCHER (Fuzzel Spotlight), NOTIFICATIONS (Mako), LOCK (Swaylock-Effects) & IDLE
  # ---------------------------------------------------------------------------
  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        font = "Inter:size=12.5";
        prompt = "  ";
        width = 44;
        lines = 9;
        horizontal-pad = 18;
        vertical-pad = 14;
        inner-pad = 10;
        icon-theme = "WhiteSur-dark";
        terminal = "${pkgs.kitty}/bin/kitty";
      };
      colors = {
        background = "1c1c1ef2";
        text = "f2f2f7ff";
        match = "64d2ffff";
        selection = "0a84ffff";
        selection-text = "ffffffff";
        selection-match = "ffffffff";
        border = "ffffff26";
      };
      border = {
        width = 1;
        radius = 14;
      };
    };
  };

  services.mako = {
    enable = true;
    settings = {
      font = "Inter 11";
      anchor = "top-right";
      width = 360;
      height = 140;
      max-history = 30;
      icons = true;
      max-icon-size = 40;
      background-color = "#1c1c1ef0";
      text-color = "#f2f2f7";
      border-color = "#ffffff26";
      progress-color = "over #0a84ff";
      border-size = 1;
      border-radius = 12;
      padding = "12,14";
      margin = "12";
      default-timeout = 6000;
      "urgency=low" = {
        default-timeout = 3000;
      };
      "urgency=high" = {
        border-color = "#ff453a";
        default-timeout = 0;
      };
      "mode=do-not-disturb" = {
        invisible = 1;
      };
    };
  };

  # macOS Sequoia Liquid Glass lock screen (GPU-blurred hyprlock; zero idle RAM)
  # Matches GRUB, Plymouth LUKS2, and ReGreet login themes seamlessly.
  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        disable_loading_bar = true;
        grace = 0;
        hide_cursor = true;
        no_fade_in = false;
        ignore_empty_input = true;
      };

      background = [
        {
          monitor = "";
          path = "screenshot"; # Live frosted glass blur over workspace
          color = "rgba(14, 15, 22, 1.0)";
          blur_passes = 3;
          blur_size = 7;
          noise = 0.012;
          contrast = 1.06;
          brightness = 0.72;
          vibrancy = 0.22;
          vibrancy_darkness = 0.08;
        }
      ];

      # Top-left subtle host badge
      label = [
        {
          monitor = "";
          text = "󰌓  ${userConfig.hostname}  ·  NixOS 26.11";
          color = "rgba(242, 242, 247, 0.72)";
          font_size = 13;
          font_family = "Inter";
          position = "32, -26";
          halign = "left";
          valign = "top";
          zindex = 5;
        }
        # Top-right live Wi-Fi & Battery status pill
        {
          monitor = "";
          text = "cmd[update:10000] lock-status";
          color = "rgba(242, 242, 247, 0.85)";
          font_size = 13;
          font_family = "JetBrainsMono Nerd Font";
          position = "-32, -26";
          halign = "right";
          valign = "top";
          zindex = 5;
        }
        # macOS Lock Screen Date
        {
          monitor = "";
          text = "cmd[update:60000] date +\"%A, %B %-d\"";
          color = "rgba(242, 242, 247, 0.82)";
          font_size = 20;
          font_family = "Inter";
          position = "0, -108";
          halign = "center";
          valign = "top";
          zindex = 5;
        }
        # Giant crisp macOS Lock Screen Time
        {
          monitor = "";
          text = "cmd[update:1000] date +\"%H:%M\"";
          color = "rgba(242, 242, 247, 0.96)";
          font_size = 94;
          font_family = "Inter Bold";
          position = "0, -142";
          halign = "center";
          valign = "top";
          shadow_passes = 2;
          shadow_size = 6;
          shadow_color = "rgba(0, 0, 0, 0.45)";
          zindex = 5;
        }
        # Username inside centered frosted card
        {
          monitor = "";
          text = "${userConfig.username}";
          color = "rgba(242, 242, 247, 0.96)";
          font_size = 20;
          font_family = "Inter Bold";
          position = "0, -40";
          halign = "center";
          valign = "center";
          zindex = 5;
        }
        {
          monitor = "";
          text = "Locked  ·  Enter password to resume";
          color = "rgba(168, 168, 176, 0.90)";
          font_size = 12;
          font_family = "Inter";
          position = "0, -68";
          halign = "center";
          valign = "center";
          zindex = 5;
        }
        # Live Now Playing media widget (hidden when idle)
        {
          monitor = "";
          text = "cmd[update:3000] lock-media";
          color = "rgba(100, 210, 255, 0.92)";
          font_size = 13;
          font_family = "Inter Medium";
          position = "0, 76";
          halign = "center";
          valign = "bottom";
          zindex = 5;
        }
        # Live local AI model badge (hidden when unloaded)
        {
          monitor = "";
          text = "cmd[update:5000] lock-ai";
          color = "rgba(48, 209, 88, 0.88)";
          font_size = 12;
          font_family = "JetBrainsMono Nerd Font";
          position = "0, 50";
          halign = "center";
          valign = "bottom";
          zindex = 5;
        }
        # Bottom subtle hint
        {
          monitor = "";
          text = "Enter  Unlock   ·   Caps Lock aware";
          color = "rgba(152, 152, 157, 0.72)";
          font_size = 11;
          font_family = "JetBrainsMono Nerd Font";
          position = "0, 24";
          halign = "center";
          valign = "bottom";
          zindex = 5;
        }
      ];

      # Frosted dark glass card backing the user emblem & password pill
      shape = [
        {
          monitor = "";
          size = "432, 260";
          color = "rgba(24, 25, 32, 0.62)";
          rounding = 26;
          border_size = 1;
          border_color = "rgba(255, 255, 255, 0.18)";
          position = "0, -56";
          halign = "center";
          valign = "center";
          shadow_passes = 3;
          shadow_size = 12;
          shadow_color = "rgba(0, 0, 0, 0.45)";
          zindex = 1;
        }
        # Circular frosted avatar ring behind NixOS snowflake
        {
          monitor = "";
          size = "72, 72";
          color = "rgba(255, 255, 255, 0.10)";
          rounding = -1;
          border_size = 1;
          border_color = "rgba(255, 255, 255, 0.24)";
          position = "0, 14";
          halign = "center";
          valign = "center";
          zindex = 2;
        }
      ];

      # Crisp white NixOS snowflake emblem inside the circular avatar ring
      image = [
        {
          monitor = "";
          path = "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake-white.png";
          size = 44;
          border_size = 0;
          rounding = 0;
          position = "0, 14";
          halign = "center";
          valign = "center";
          zindex = 3;
        }
      ];

      # Sequoia Blue focus-ring password capsule with glowing dots, Caps Lock & attempt count
      input-field = [
        {
          monitor = "";
          size = "328, 46";
          outline_thickness = 2;
          dots_size = 0.24;
          dots_spacing = 0.28;
          dots_center = true;
          outer_color = "rgba(10, 132, 255, 0.85)";
          inner_color = "rgba(16, 17, 24, 0.78)";
          font_color = "rgb(242, 242, 247)";
          check_color = "rgb(100, 210, 255)";
          fail_color = "rgb(255, 69, 58)";
          capslock_color = "rgb(255, 214, 10)";
          fade_on_empty = false;
          rounding = 14;
          placeholder_text = "<i>Enter Password</i>";
          fail_text = "<i>Wrong password ($ATTEMPTS)</i>";
          position = "0, -124";
          halign = "center";
          valign = "center";
          zindex = 5;
        }
      ];
    };
  };

  services.swayidle = {
    enable = true;
    events = {
      before-sleep = "pidof hyprlock || ${pkgs.hyprlock}/bin/hyprlock --no-fade-in";
      after-resume = "${pkgs.niri}/bin/niri msg action power-on-monitors";
      lock = "pidof hyprlock || ${pkgs.hyprlock}/bin/hyprlock";
    };
    timeouts = [
      {
        timeout = 420; # 7 min -> lock screen (5s grace cancels accidental lock)
        command = "pidof hyprlock || ${pkgs.hyprlock}/bin/hyprlock --grace 5";
      }
      {
        timeout = 600; # 10 min -> turn off eDP display via Niri
        command = "${pkgs.niri}/bin/niri msg action power-off-monitors";
        resumeCommand = "${pkgs.niri}/bin/niri msg action power-on-monitors";
      }
    ];
  };

  # ---------------------------------------------------------------------------
  # 3. TERMINAL (Kitty macOS Dark Glass), MULTIPLEXER (Zellij), ZSH + OMZ + P10K
  # ---------------------------------------------------------------------------
  programs.kitty = {
    enable = true;
    font = {
      name = "JetBrainsMono Nerd Font";
      size = 11.5;
    };
    settings = {
      confirm_os_window_close = 0;
      window_padding_width = 10;
      enable_audio_bell = false;
      scrollback_lines = 10000;
      wayland_titlebar_color = "background";
      cursor_shape = "beam";
      background_opacity = "0.92";
      shell_integration = "enabled";

      # macOS Sequoia Dark Glass palette (self-contained — never breaks on kitty-themes renames)
      foreground = "#f2f2f7";
      background = "#16161a";
      selection_foreground = "#ffffff";
      selection_background = "#0a84ff";
      cursor = "#64d2ff";
      cursor_text_color = "#16161a";
      url_color = "#64d2ff";

      color0 = "#2c2c2e";
      color8 = "#636366";
      color1 = "#ff453a";
      color9 = "#ff6961";
      color2 = "#30d158";
      color10 = "#4cd964";
      color3 = "#ffd60a";
      color11 = "#ffe66d";
      color4 = "#0a84ff";
      color12 = "#5ac8fa";
      color5 = "#bf5af2";
      color13 = "#da8fff";
      color6 = "#64d2ff";
      color14 = "#70d7ff";
      color7 = "#d1d1d6";
      color15 = "#ffffff";
    };
  };

  programs.zellij = {
    enable = true;
    settings = {
      default_shell = "${pkgs.zsh}/bin/zsh";
      default_layout = "compact";
      pane_frames = false;
      copy_on_select = true;
      copy_command = "${pkgs.wl-clipboard}/bin/wl-copy";
      theme = "tokyo-night";
      # Disable periodic scrollback serialization to avoid background writes on the DRAM-less SSD
      session_serialization = false;
      show_startup_tips = false;
    };
  };

  programs.fastfetch.enable = true;

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    history = {
      size = 20000;
      save = 20000;
      ignoreDups = true;
      share = true;
    };

    oh-my-zsh = {
      enable = true;
      # Keep OMZ theme blank so Powerlevel10k loads cleanly via pkgs.zsh-powerlevel10k below
      theme = "";
      plugins = [
        "git"
        "sudo"
        "colored-man-pages"
        "extract"
        "python"
        "history-substring-search"
      ];
    };

    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
    ];

    initContent = lib.mkMerge [
      # Run fastfetch BEFORE Powerlevel10k instant prompt so there is zero console-output warning
      (lib.mkOrder 400 ''
        if [[ -o interactive && -t 1 && -z "''${FASTFETCH_SHOWN:-}" && -z "''${NVIM:-}" && -z "''${INSIDE_EMACS:-}" && "''${TERM:-}" != "dumb" && "''${TERM:-}" != "linux" ]]; then
          export FASTFETCH_SHOWN=1
          command -v fastfetch >/dev/null 2>&1 && fastfetch
        fi
      '')
      # Early block: Powerlevel10k instant prompt (must run near top of .zshrc)
      (lib.mkOrder 500 ''
        if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
          source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
        fi
      '')
      # Late block: Load user's Powerlevel10k config (run `p10k configure` anytime to customize)
      (lib.mkOrder 1500 ''
        [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
      '')
    ];

    shellAliases = {
      ll = "eza -lah --icons";
      lg = "lazygit";
      cat = "bat --paging=never";
      keys = "quick-guide";
      zj = "zellij";
      zja = "zellij attach -c work";
      # Rebuild NixOS cleanly from your ~/nix flake repo
      rebuild = "sudo nixos-rebuild switch --flake ~/nix#${userConfig.hostname}";
      # Free up Nix store space immediately if needed
      clean-nix = "sudo nix-collect-garbage --delete-older-than 7d && nix store optimise";
      # Live realtime writing loops (aux files stay in tmpfs /tmp!)
      tex-watch = "latexmk -pvc -pdf -view=none";
      typ-watch = "typst watch";
      # Quick SSD wear check
      ssd-health = "sudo nvme smart-log /dev/nvme0 | grep -E 'percentage_used|data_units_written|temperature|unsafe_shutdowns'";
    };
  };

  # Seed a clean, fast Powerlevel10k Lean config on first activation (writable so `p10k configure` works anytime)
  home.activation.seedP10kConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "$HOME/.p10k.zsh" ]; then
      install -m 644 ${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k/config/p10k-lean.zsh "$HOME/.p10k.zsh"
    fi
  '';

  # Seed LazyVim config on first activation (kept writable so :Lazy, :LazyExtras & lazy-lock.json work cleanly)
  home.activation.seedLazyVim = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    src="${./nvim}"
    dest="$HOME/.config/nvim"
    mkdir -p "$dest"
    find "$src" -type f | while IFS= read -r f; do
      rel="''${f#"$src"/}"
      target="$dest/$rel"
      if [ ! -e "$target" ]; then
        mkdir -p "$(dirname "$target")"
        install -m 644 "$f" "$target"
      fi
    done
  '';

  # ---------------------------------------------------------------------------
  # 4. GIT, DELTA & SSH CLIENT (Home Manager 26.11 modern syntax)
  # ---------------------------------------------------------------------------
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = userConfig.fullName;
        email = userConfig.email;
      };
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
      core.autocrlf = "input";
      diff.algorithm = "histogram";
    };
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      line-numbers = true;
      side-by-side = false;
    };
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" = {
        AddKeysToAgent = "yes";
        ServerAliveInterval = 60;
        ServerAliveCountMax = 3;
        HashKnownHosts = true;
      };
      "github.com" = {
        User = "git";
        IdentityFile = [ "~/.ssh/id_ed25519" ];
      };
    };
  };

  # ---------------------------------------------------------------------------
  # 5. ACADEMIC WRITING & READING CONFIGS (Zero-SSD-Churn LaTeX + SyncTeX + Zed)
  # ---------------------------------------------------------------------------
  # Route ALL LaTeX auxiliary churn (.aux/.log/.fls/.fdb_latexmk/.bbl/.toc) into tmpfs /tmp!
  # Keeps Git repos spotless AND prevents continuous live-preview compiles from hammering the SSD.
  home.file.".latexmkrc".text = ''
    $pdf_mode = 1;
    $emulate_aux = 1;
    $aux_dir = '/tmp/latexmk-aux';
    $pdflatex = 'pdflatex -synctex=1 -interaction=nonstopmode -file-line-error %O %S';
    $bibtex_use = 2;
    $pdf_previewer = 'zathura %O %S';
  '';

  # Default handlers: native GTK3 Evince (PDF), imv (images), xarchiver (archives)
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "application/pdf" = [ "org.gnome.Evince.desktop" ];
      "image/png" = [ "imv.desktop" ];
      "image/jpeg" = [ "imv.desktop" ];
      "image/webp" = [ "imv.desktop" ];
      "image/svg+xml" = [ "imv.desktop" ];
      "application/zip" = [ "xarchiver.desktop" ];
      "application/x-tar" = [ "xarchiver.desktop" ];
      "application/gzip" = [ "xarchiver.desktop" ];
      "application/x-7z-compressed" = [ "xarchiver.desktop" ];
    };
  };

  # Ultra-light SyncTeX live-preview PDF viewer (~30 MB RAM, macOS Sequoia dark palette)
  programs.zathura = {
    enable = true;
    options = {
      synctex = true;
      selection-clipboard = "clipboard";
      recolor-keephue = true;
      default-bg = "#16161a";
      default-fg = "#e5e5ea";
      statusbar-bg = "#1c1c1e";
      statusbar-fg = "#f2f2f7";
      inputbar-bg = "#1c1c1e";
      inputbar-fg = "#f2f2f7";
      highlight-color = "rgba(10, 132, 255, 0.35)";
      highlight-active-color = "rgba(100, 210, 255, 0.55)";
      recolor-lightcolor = "#16161a";
      recolor-darkcolor = "#e5e5ea";
      font = "JetBrainsMono Nerd Font 10.5";
      statusbar-home-tilde = true;
      window-title-basename = true;
    };
  };

  # Zed editor pre-wired with local Vulkan HuggingFace endpoint + Typst/LaTeX LSPs + low telemetry
  xdg.configFile."zed/settings.json".text = builtins.toJSON {
    telemetry = {
      diagnostics = false;
      metrics = false;
    };
    buffer_font_family = "JetBrainsMono Nerd Font";
    buffer_font_size = 13;
    ui_font_size = 14;
    theme = {
      mode = "dark";
      dark = "One Dark";
      light = "One Light";
    };
    autosave = {
      after_delay = {
        milliseconds = 800;
      };
    };
    format_on_save = "on";
    language_models = {
      openai_compatible = {
        "Local Vulkan (llama-swap)" = {
          api_url = "http://127.0.0.1:8080/v1";
          available_models = [
            { name = "qwen3-4b"; display_name = "Qwen3 4B (Fast Local)"; max_tokens = 16384; }
            { name = "gemma3-4b"; display_name = "Gemma 3 4B (Vision Local)"; max_tokens = 16384; }
            { name = "qwen3-8b"; display_name = "Qwen3 8B (Reasoning Local)"; max_tokens = 16384; }
            { name = "qwen2.5-coder-7b"; display_name = "Qwen2.5 Coder 7B (Local)"; max_tokens = 16384; }
          ];
        };
      };
    };
    lsp = {
      tinymist = {
        settings = {
          exportPdf = "onSave";
          outputPath = "$root/$name";
        };
      };
    };
  };

  # OpenCode CLI pre-wired to local Vulkan llama-swap for interactive /models & / fuzzy commands
  # (Keep small_model unset so llama-swap does not thrash models on 16 GB RAM for title generation)
  xdg.configFile."opencode/opencode.json".text = builtins.toJSON {
    "$schema" = "https://opencode.ai/config.json";
    autoupdate = false;
    share = "disabled";
    model = "local/qwen3-4b";
    provider = {
      local = {
        npm = "@ai-sdk/openai-compatible";
        name = "Local Vulkan (llama-swap)";
        options = {
          baseURL = "http://127.0.0.1:8080/v1";
          apiKey = "local";
        };
        models = {
          qwen3-4b = {
            name = "Qwen3 4B (Fast Local)";
            reasoning = true;
            tool_call = true;
            limit = { context = 16384; output = 4096; };
            cost = { input = 0; output = 0; };
          };
          gemma3-4b = {
            name = "Gemma 3 4B (Vision Local)";
            attachment = true;
            tool_call = false;
            modalities = { input = [ "text" "image" ]; output = [ "text" ]; };
            limit = { context = 16384; output = 4096; };
            cost = { input = 0; output = 0; };
          };
          qwen3-8b = {
            name = "Qwen3 8B (Reasoning Local)";
            reasoning = true;
            tool_call = true;
            limit = { context = 16384; output = 4096; };
            cost = { input = 0; output = 0; };
          };
          "qwen2.5-coder-7b" = {
            name = "Qwen2.5 Coder 7B (Coding Local)";
            tool_call = true;
            limit = { context = 16384; output = 4096; };
            cost = { input = 0; output = 0; };
          };
        };
      };
    };
    command = {
      local-status = {
        description = "Show running local Vulkan model and available llama-swap models";
        template = ''
          Summarize this live local AI status concisely (do not modify any files):

          ```json
          !`curl -s http://127.0.0.1:8080/running`
          ```

          ```text
          !`curl -s http://127.0.0.1:8080/v1/models | jq -r '.data[] | "\(.id): \(.status.value)"'`
          ```
        '';
      };
      review = {
        description = "Review code, diffs, or scripts for bugs and edge cases";
        template = "Review $ARGUMENTS for bugs, edge cases, and regressions. Report findings concisely with file paths and line numbers.";
      };
      paper = {
        description = "Proofread LaTeX/Typst draft for clarity, grammar, and academic tone";
        template = "Proofread $ARGUMENTS for clarity, grammar, academic tone, notation consistency, and missing citations. Suggest concise edits without changing technical meaning.";
      };
      explain = {
        description = "Explain code, math, equations, or errors concisely";
        template = "Explain $ARGUMENTS clearly and concisely.";
      };
      commit = {
        description = "Draft a concise commit message from the current git diff";
        template = ''
          Draft a concise conventional commit message for these changes (do not run git commit):

          ```text
          !`git status --short`
          ```

          ```diff
          !`git diff --staged; git diff`
          ```
        '';
      };
    };
  };

  # Sioyek research-reading defaults (macOS Sequoia dark palette, smooth zoom)
  xdg.configFile."sioyek/prefs_user.config".text = ''
    should_launch_new_window 1
    startup_commands toggle_statusbar
    zoom_inc_factor 1.15
    wheel_zoom_on_cursor 1
    dark_mode_background_color 0.086 0.086 0.102
    custom_background_color 0.086 0.086 0.102
    custom_text_color 0.898 0.898 0.918
    status_bar_color 0.110 0.110 0.118
    status_bar_text_color 0.949 0.949 0.969
    search_highlight_color 0.039 0.518 1.000
    synctex_highlight_color 0.392 0.824 1.000
    status_bar_font_size 14
  '';
}
