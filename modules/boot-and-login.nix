# Cohesive macOS Sequoia Dark Glass boot & login experience (0 MB idle RAM after Niri starts):
# - Stage 2 (LUKS2 encryption screen): custom Plymouth script theme matching home/niri/wallpaper.png
# - Stage 3 (Login screen): ReGreet 0.5 (GTK4) inside Cage with WhiteSur-Dark, Inter & frosted glass CSS
{ config, pkgs, lib, userConfig, ... }:

let
  pillowPy = pkgs.python3.withPackages (ps: [ ps.pillow ]);

  # Build all anti-aliased Sequoia Dark Glass Plymouth PNG assets deterministically at build time
  sequoiaPlymouthAssets = pkgs.runCommand "sequoia-plymouth-assets"
    {
      nativeBuildInputs = [ pillowPy ];
      wallpaper = ../home/niri/wallpaper.png;
      nixLogo = "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake-white.png";
    }
    ''
      mkdir -p "$out"
      python3 - <<'PY'
      import math, os
      from PIL import Image, ImageDraw

      out = os.environ["out"]

      # 1. Background: wallpaper with subtle dark atmospheric vignette matching #141418
      w, h = 1920, 1080
      bg = Image.open(os.environ["wallpaper"]).convert("RGBA").resize((w, h), Image.Resampling.LANCZOS)
      overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
      px = overlay.load()
      cx, cy = w / 2.0, h / 2.0
      max_d = math.hypot(cx, cy)
      for y in range(0, h, 4):
          dy = (y - cy) / max_d
          for x in range(0, w, 4):
              dx = (x - cx) / max_d
              d = min(1.0, math.hypot(dx, dy) / 0.85)
              alpha = int(75 + 140 * (d ** 1.6))
              c = (20, 20, 24, alpha)
              for yy in range(y, min(y + 4, h)):
                  for xx in range(x, min(x + 4, w)):
                      px[xx, yy] = c
      bg = Image.alpha_composite(bg, overlay).convert("RGB")
      bg.save(f"{out}/background.png", "PNG", optimize=True)

      # 2. Crisp white NixOS snowflake logo (92x92)
      logo = Image.open(os.environ["nixLogo"]).convert("RGBA").resize((92, 92), Image.Resampling.LANCZOS)
      logo.save(f"{out}/logo.png", "PNG")

      # 3. Frosted dark glass LUKS password pill (400x52, 4x supersampled for crisp rounded border)
      scale = 4
      pw, ph = 400 * scale, 52 * scale
      pill = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
      d = ImageDraw.Draw(pill)
      d.rounded_rectangle(
          [2, 2, pw - 3, ph - 3],
          radius=16 * scale,
          fill=(28, 28, 30, 208),
          outline=(255, 255, 255, 58),
          width=scale,
      )
      pill.resize((400, 52), Image.Resampling.LANCZOS).save(f"{out}/password-box.png", "PNG")

      # 4. Crisp password dot bullet (10x10, supersampled)
      b = Image.new("RGBA", (10 * scale, 10 * scale), (0, 0, 0, 0))
      bd = ImageDraw.Draw(b)
      bd.ellipse([scale, scale, 9 * scale - 1, 9 * scale - 1], fill=(242, 242, 247, 255))
      b.resize((10, 10), Image.Resampling.LANCZOS).save(f"{out}/bullet.png", "PNG")

      # 5. Sleek boot progress track (240x6) & Sequoia Blue fill (240x6)
      tw, th = 240 * scale, 6 * scale
      track = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
      ImageDraw.Draw(track).rounded_rectangle([0, 0, tw - 1, th - 1], radius=3 * scale, fill=(255, 255, 255, 42))
      track.resize((240, 6), Image.Resampling.LANCZOS).save(f"{out}/progress-track.png", "PNG")

      fill = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
      ImageDraw.Draw(fill).rounded_rectangle([0, 0, tw - 1, th - 1], radius=3 * scale, fill=(10, 132, 255, 255))
      fill.resize((240, 6), Image.Resampling.LANCZOS).save(f"{out}/progress-fill.png", "PNG")
      PY
    '';

  sequoiaPlymouthTheme = pkgs.runCommand "plymouth-theme-sequoia-dark" { } ''
    dir="$out/share/plymouth/themes/sequoia-dark"
    mkdir -p "$dir"
    cp ${sequoiaPlymouthAssets}/*.png "$dir/"

    cat > "$dir/sequoia-dark.plymouth" <<EOF
    [Plymouth Theme]
    Name=Sequoia Dark Glass
    Description=Minimal macOS Sequoia-inspired dark glass theme for hp255g9
    ModuleName=script

    [script]
    ImageDir=$dir
    ScriptFile=$dir/sequoia-dark.script
    EOF

    cat > "$dir/sequoia-dark.script" <<'EOF'
    // Sequoia Dark Glass Plymouth theme (LUKS2 prompt + silent boot progress)
    Window.SetBackgroundTopColor(0.078, 0.078, 0.094);
    Window.SetBackgroundBottomColor(0.078, 0.078, 0.094);

    screen_w = Window.GetWidth();
    screen_h = Window.GetHeight();
    cx = screen_w / 2;
    cy = screen_h / 2;

    // Background wallpaper scaled to cover current output resolution
    bg_raw = Image("background.png");
    bg_img = bg_raw.Scale(screen_w, screen_h);
    bg_sprite = Sprite(bg_img);
    bg_sprite.SetPosition(0, 0, -100);

    // NixOS white snowflake emblem
    logo_img = Image("logo.png");
    logo_sprite = Sprite(logo_img);
    logo_sprite.SetPosition(cx - logo_img.GetWidth() / 2, cy - 118, 10);

    // Progress bar (shown during normal boot)
    track_img = Image("progress-track.png");
    fill_raw = Image("progress-fill.png");
    track_sprite = Sprite(track_img);
    track_sprite.SetPosition(cx - track_img.GetWidth() / 2, cy + 28, 10);
    fill_sprite = Sprite();
    fill_sprite.SetPosition(cx - track_img.GetWidth() / 2, cy + 28, 11);

    // LUKS2 frosted dark glass password pill & dots
    box_img = Image("password-box.png");
    box_sprite = Sprite(box_img);
    box_sprite.SetPosition(cx - box_img.GetWidth() / 2, cy + 16, 20);
    box_sprite.SetOpacity(0);

    bullet_img = Image("bullet.png");
    bullet_sprites = [];
    max_bullets = 26;
    bullet_spacing = 14;

    prompt_sprite = Sprite();
    prompt_sprite.SetOpacity(0);

    message_sprite = Sprite();
    message_sprite.SetOpacity(0);

    caps_sprite = Sprite();
    caps_sprite.SetOpacity(0);

    // Subtle bottom hint
    hint_img = Image.Text("Press Esc for boot log", 0.596, 0.596, 0.616, 0.85, "Inter 10");
    hint_sprite = Sprite(hint_img);
    hint_sprite.SetPosition(cx - hint_img.GetWidth() / 2, screen_h - 44, 5);

    global.in_password = 0;

    fun hide_bullets() {
      for (i = 0; i < max_bullets; i++) {
        if (bullet_sprites[i]) {
          bullet_sprites[i].SetOpacity(0);
        }
      }
    }

    fun show_prompt(text) {
      if (text == "" || text == NULL) {
        text = "Enter disk passphrase";
      }
      img = Image.Text(text, 0.898, 0.898, 0.918, 1, "Inter 12");
      prompt_sprite.SetImage(img);
      prompt_sprite.SetPosition(cx - img.GetWidth() / 2, cy - 12, 25);
      prompt_sprite.SetOpacity(1);
    }

    fun update_capslock() {
      if (global.in_password == 1 && Plymouth.GetCapslockState()) {
        img = Image.Text("Caps Lock is on", 1.0, 0.902, 0.427, 1, "Inter 11");
        caps_sprite.SetImage(img);
        caps_sprite.SetPosition(cx - img.GetWidth() / 2, cy + 82, 25);
        caps_sprite.SetOpacity(1);
      } else {
        caps_sprite.SetOpacity(0);
      }
    }

    fun display_normal_callback() {
      global.in_password = 0;
      box_sprite.SetOpacity(0);
      prompt_sprite.SetOpacity(0);
      caps_sprite.SetOpacity(0);
      hide_bullets();
      track_sprite.SetOpacity(1);
      fill_sprite.SetOpacity(1);
    }

    fun display_password_callback(prompt, bullets) {
      global.in_password = 1;
      track_sprite.SetOpacity(0);
      fill_sprite.SetOpacity(0);
      box_sprite.SetOpacity(1);
      show_prompt(prompt);
      update_capslock();

      hide_bullets();
      count = bullets;
      if (count > max_bullets) {
        count = max_bullets;
      }
      total_w = count * bullet_spacing - (bullet_spacing - bullet_img.GetWidth());
      start_x = cx - total_w / 2;
      bullet_y = cy + 16 + (box_img.GetHeight() - bullet_img.GetHeight()) / 2;

      for (i = 0; i < count; i++) {
        if (!bullet_sprites[i]) {
          bullet_sprites[i] = Sprite(bullet_img);
        }
        bullet_sprites[i].SetPosition(start_x + i * bullet_spacing, bullet_y, 25);
        bullet_sprites[i].SetOpacity(1);
      }
    }

    fun display_question_callback(prompt, entry) {
      global.in_password = 0;
      track_sprite.SetOpacity(0);
      fill_sprite.SetOpacity(0);
      hide_bullets();
      box_sprite.SetOpacity(1);
      show_prompt(prompt);
      if (entry != "" && entry != NULL) {
        e_img = Image.Text(entry, 0.949, 0.949, 0.969, 1, "Inter 12");
        message_sprite.SetImage(e_img);
        message_sprite.SetPosition(cx - e_img.GetWidth() / 2, cy + 34, 25);
        message_sprite.SetOpacity(1);
      }
    }

    fun display_message_callback(text) {
      if (text == "" || text == NULL) {
        message_sprite.SetOpacity(0);
        return;
      }
      // Highlight messages (wrong passphrase / status) in soft Sequoia red
      m_img = Image.Text(text, 1.0, 0.624, 0.604, 1, "Inter 11");
      message_sprite.SetImage(m_img);
      message_sprite.SetPosition(cx - m_img.GetWidth() / 2, cy + 108, 25);
      message_sprite.SetOpacity(1);
    }

    fun boot_progress_callback(duration, progress) {
      if (global.in_password == 1) {
        return;
      }
      pw = Math.Int(track_img.GetWidth() * progress);
      if (pw < 8) {
        pw = 8;
      }
      if (pw > track_img.GetWidth()) {
        pw = track_img.GetWidth();
      }
      fill_sprite.SetImage(fill_raw.Crop(0, 0, pw, track_img.GetHeight()));
    }

    fun refresh_callback() {
      update_capslock();
    }

    fun quit_callback() {
      logo_sprite.SetOpacity(0);
      track_sprite.SetOpacity(0);
      fill_sprite.SetOpacity(0);
      box_sprite.SetOpacity(0);
      prompt_sprite.SetOpacity(0);
      message_sprite.SetOpacity(0);
      caps_sprite.SetOpacity(0);
      hint_sprite.SetOpacity(0);
      hide_bullets();
    }

    Plymouth.SetDisplayNormalFunction(display_normal_callback);
    Plymouth.SetDisplayPasswordFunction(display_password_callback);
    Plymouth.SetDisplayQuestionFunction(display_question_callback);
    Plymouth.SetDisplayMessageFunction(display_message_callback);
    Plymouth.SetBootProgressFunction(boot_progress_callback);
    Plymouth.SetRefreshFunction(refresh_callback);
    Plymouth.SetQuitFunction(quit_callback);
    EOF
  '';
in
{
  # ---------------------------------------------------------------------------
  # 1. SILENT FLICKER-FREE BOOT + CUSTOM SEQUOIA PLYMOUTH LUKS2 SCREEN
  # (Early amdgpu KMS is already enabled in hosts/hp255g9/hardware.nix;
  #  NixOS 26.11 uses systemd initrd by default; plymouth module adds "splash".)
  # ---------------------------------------------------------------------------
  boot.consoleLogLevel = 3;
  boot.kernelParams = [
    "loglevel=3"
    "rd.systemd.show_status=auto"
    "rd.udev.log_level=3"
    "udev.log_priority=3"
    "vt.global_cursor_default=0"
  ];

  boot.plymouth = {
    enable = true;
    theme = "sequoia-dark";
    themePackages = [ sequoiaPlymouthTheme ];
    font = "${pkgs.inter}/share/fonts/truetype/InterVariable.ttf";
  };

  # ---------------------------------------------------------------------------
  # 2. REGREET (GTK4) + CAGE VIA GREETD — MACOS SEQUOIA DARK GLASS LOGIN SCREEN
  # Zero GDM/SDDM bloat; exits completely on login (0 MB idle RAM during work).
  # Note: NixOS 26.11 renamed programs.regreet -> services.displayManager.regreet.
  # ---------------------------------------------------------------------------
  services.displayManager.regreet = {
    enable = true;

    theme = {
      name = "WhiteSur-Dark";
      package = pkgs.whitesur-gtk-theme;
    };
    iconTheme = {
      name = "WhiteSur-dark";
      package = pkgs.whitesur-icon-theme;
    };
    cursorTheme = {
      name = "macOS";
      package = pkgs.apple-cursor;
    };
    font = {
      name = "Inter";
      package = pkgs.inter;
      size = 12;
    };

    settings = {
      background = {
        path = ../home/niri/wallpaper.png;
        fit = "Cover";
      };
      GTK = {
        application_prefer_dark_theme = true;
      };
      appearance = {
        greeting_msg = "Welcome back";
      };
      widget.clock = {
        format = "%a, %b %d  %H:%M";
        resolution = "1s";
        timezone = userConfig.timeZone;
      };
      commands = {
        reboot = [ "systemctl" "reboot" ];
        poweroff = [ "systemctl" "poweroff" ];
      };
    };

    extraCss = ''
      /* macOS Sequoia Dark Glass styling layered cleanly over WhiteSur-Dark GTK4 */
      window,
      window.background {
        background-color: #141418;
        color: #f2f2f7;
        font-family: "Inter", "JetBrainsMono Nerd Font", sans-serif;
      }

      frame > border,
      frame {
        background-color: rgba(28, 28, 30, 0.78);
        border: 1px solid rgba(255, 255, 255, 0.16);
        border-radius: 18px;
        padding: 20px 24px;
        box-shadow: 0 20px 48px rgba(0, 0, 0, 0.55);
      }

      label {
        color: #f2f2f7;
      }

      entry,
      passwordentry,
      combobox button,
      dropdown button {
        background-color: rgba(255, 255, 255, 0.08);
        color: #f2f2f7;
        border: 1px solid rgba(255, 255, 255, 0.14);
        border-radius: 10px;
        padding: 6px 10px;
        min-height: 36px;
      }

      entry:focus-within,
      entry:focus,
      passwordentry:focus-within {
        border-color: #0a84ff;
        box-shadow: 0 0 0 2px rgba(10, 132, 255, 0.35);
      }

      button {
        background-color: rgba(255, 255, 255, 0.10);
        color: #f2f2f7;
        border: 1px solid rgba(255, 255, 255, 0.14);
        border-radius: 10px;
        padding: 6px 14px;
      }

      button:hover {
        background-color: rgba(255, 255, 255, 0.18);
      }

      button.suggested-action {
        background-color: #0a84ff;
        border-color: #0a84ff;
        color: #ffffff;
        font-weight: 600;
      }

      button.suggested-action:hover {
        background-color: #2b95ff;
      }

      button.destructive-action {
        background-color: rgba(255, 69, 58, 0.22);
        border-color: rgba(255, 69, 58, 0.35);
        color: #ff9f9a;
      }

      button.destructive-action:hover {
        background-color: rgba(255, 69, 58, 0.42);
        color: #ffffff;
      }

      popover contents {
        background-color: rgba(28, 28, 30, 0.96);
        border: 1px solid rgba(255, 255, 255, 0.14);
        border-radius: 12px;
      }
    '';
  };
}
