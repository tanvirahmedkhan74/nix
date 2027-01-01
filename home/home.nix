{ config, pkgs, lib, userConfig, ... }:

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
  };

  # ---------------------------------------------------------------------------
  # 1. NIRI & WAYBAR (Mostly-factory, clean, zero-friction)
  # ---------------------------------------------------------------------------
  xdg.configFile."niri/config.kdl".source = ./niri/config.kdl;
  xdg.configFile."waybar/config.jsonc".source = ./waybar/config.jsonc;
  xdg.configFile."waybar/style.css".source = ./waybar/style.css;

  # Waybar as a clean systemd user service bound to Niri's graphical-session.target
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

  # ---------------------------------------------------------------------------
  # 2. LAUNCHER (Fuzzel), NOTIFICATIONS (Mako), IDLE/LOCK (Swayidle)
  # ---------------------------------------------------------------------------
  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        font = "JetBrainsMono Nerd Font:size=12";
        prompt = "» ";
        width = 42;
        lines = 10;
        inner-pad = 10;
        terminal = "${pkgs.kitty}/bin/kitty";
      };
      colors = {
        background = "161821ee";
        text = "d2d4deff";
        match = "84a0c6ff";
        selection = "2e3448ff";
        selection-text = "ffffffff";
        border = "84a0c6ff";
      };
      border = {
        width = 2;
        radius = 8;
      };
    };
  };

  services.mako = {
    enable = true;
    settings = {
      font = "JetBrainsMono Nerd Font 11";
      background-color = "#161821";
      text-color = "#d2d4de";
      border-color = "#84a0c6";
      border-size = 2;
      border-radius = 6;
      default-timeout = 5000;
      "urgency=high" = {
        border-color = "#e27878";
        default-timeout = 0;
      };
    };
  };

  services.swayidle = {
    enable = true;
    events = {
      before-sleep = "${pkgs.swaylock}/bin/swaylock -f -c 161821";
      lock = "${pkgs.swaylock}/bin/swaylock -f -c 161821";
    };
    timeouts = [
      {
        timeout = 420; # 7 min -> lock screen
        command = "${pkgs.swaylock}/bin/swaylock -f -c 161821";
      }
      {
        timeout = 600; # 10 min -> turn off eDP display via Niri
        command = "${pkgs.niri}/bin/niri msg action power-off-monitors";
        resumeCommand = "${pkgs.niri}/bin/niri msg action power-on-monitors";
      }
    ];
  };

  # ---------------------------------------------------------------------------
  # 3. TERMINAL (Kitty), MULTIPLEXER (Zellij), ZSH + OH MY ZSH + POWERLEVEL10K
  # ---------------------------------------------------------------------------
  programs.kitty = {
    enable = true;
    themeFile = "TokyoNight";
    font = {
      name = "JetBrainsMono Nerd Font";
      size = 11.5;
    };
    settings = {
      confirm_os_window_close = 0;
      window_padding_width = 6;
      enable_audio_bell = false;
      scrollback_lines = 10000;
      wayland_titlebar_color = "background";
      cursor_shape = "beam";
      background_opacity = "0.96";
      shell_integration = "enabled";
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
      zj = "zellij";
      zja = "zellij attach -c work";
      # Rebuild NixOS cleanly from your ~/nix flake repo
      rebuild = "sudo nixos-rebuild switch --flake ~/nix#${userConfig.hostname}";
      # Free up Nix store space immediately if needed
      clean-nix = "sudo nix-collect-garbage --delete-older-than 7d && nix store optimise";
      # Live realtime writing loops (aux files stay in tmpfs /tmp!)
      tex-watch = "latexmk -pvc -pdf -view=none";
      typ-watch = "typst watch";
      # Point any OpenAI-compatible CLI agent at your local Vulkan HuggingFace server
      local-ai = "OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=local";
      # Quick SSD wear check
      ssd-health = "sudo nvme smart-log /dev/nvme0 | grep -E 'percentage_used|data_units_written|temperature|unsafe_shutdowns'";
    };
  };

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
    matchBlocks = {
      "*" = {
        addKeysToAgent = "yes";
        serverAliveInterval = 60;
        serverAliveCountMax = 3;
        hashKnownHosts = true;
      };
      "github.com" = {
        user = "git";
        identityFile = "~/.ssh/id_ed25519";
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

  # Ultra-light SyncTeX live-preview PDF viewer (~30 MB RAM)
  programs.zathura = {
    enable = true;
    options = {
      synctex = true;
      selection-clipboard = "clipboard";
      recolor-keephue = true;
      recolor-lightcolor = "#161821";
      recolor-darkcolor = "#d2d4de";
      font = "JetBrainsMono Nerd Font 10";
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

  # Sioyek basic research-reading defaults (dark toggle & smooth wheel)
  xdg.configFile."sioyek/prefs_user.config".text = ''
    should_launch_new_window 1
    startup_commands toggle_statusbar
    zoom_inc_factor 1.15
    wheel_zoom_on_cursor 1
  '';
}
