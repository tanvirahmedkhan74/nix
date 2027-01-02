# Unified macOS Sequoia Dark Glass boot, LUKS2 & login experience (r/unixporn polish, 0 MB idle RAM):
# - Stage 1 (Boot Menu):   GRUB 2 UEFI 1080p custom frosted-glass card theme (replaces plain systemd-boot)
# - Stage 2 (LUKS2/Splash): Custom Plymouth script theme with glass lock card, padlock ring & glowing dots
# - Stage 3 (Login Screen): ReGreet 0.5 (GTK4) over pre-blurred Sequoia backdrop with Liquid Glass CSS
{ config, pkgs, lib, userConfig, ... }:

let
  pillowPy = pkgs.python3.withPackages (ps: [ ps.pillow ]);
  interVarTtf = "${pkgs.inter}/share/fonts/truetype/InterVariable.ttf";
  monoRegTtf = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFont-Regular.ttf";
  monoBoldTtf = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFont-Bold.ttf";
  nixLogoPng = "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake-white.png";

  # Single deterministic Pillow asset generator shared across GRUB, Plymouth & ReGreet
  # so all three pre-desktop screens look seamlessly unified with the desktop Sequoia Dark Glass theme.
  sequoiaBootAssets = pkgs.runCommand "sequoia-boot-assets"
    {
      nativeBuildInputs = [ pillowPy ];
      wallpaper = ../home/niri/wallpaper.png;
      nixLogo = nixLogoPng;
      interFont = interVarTtf;
      monoFont = monoRegTtf;
      hostname = userConfig.hostname;
    }
    ''
      mkdir -p "$out/grub" "$out/plymouth" "$out/regreet"
      python3 - <<'PY'
      import math, os
      from PIL import Image, ImageDraw, ImageFilter, ImageFont

      out = os.environ["out"]
      hostname = os.environ["hostname"]
      W, H = 1920, 1080

      def load_font(path, size):
          try:
              return ImageFont.truetype(path, size)
          except Exception:
              return ImageFont.load_default()

      def make_base_backdrop(blur_radius=26, dim_center=65, dim_edge=165):
          # Rich softly blurred wallpaper with subtle atmospheric vignette & micro-contrast
          raw = Image.open(os.environ["wallpaper"]).convert("RGBA").resize((W, H), Image.Resampling.LANCZOS)
          blurred = raw.filter(ImageFilter.GaussianBlur(radius=blur_radius))

          # Build radial vignette overlay at quarter-res then upscale smoothly
          sw, sh = W // 4, H // 4
          vig = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
          px = vig.load()
          cx, cy = sw / 2.0, sh / 2.0
          max_d = math.hypot(cx, cy)
          for y in range(sh):
              dy = (y - cy) / max_d
              for x in range(sw):
                  dx = (x - cx) / max_d
                  d = min(1.0, math.hypot(dx, dy) / 0.88)
                  a = int(dim_center + (dim_edge - dim_center) * (d ** 1.55))
                  px[x, y] = (14, 15, 22, a)
          vig = vig.resize((W, H), Image.Resampling.BICUBIC)
          comp = Image.alpha_composite(blurred, vig)

          # Subtle ambient Sequoia blue/cyan glow halo behind center card
          halo = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
          hd = ImageDraw.Draw(halo)
          hd.ellipse([sw * 0.28, sh * 0.14, sw * 0.72, sh * 0.78], fill=(10, 132, 255, 28))
          hd.ellipse([sw * 0.42, sh * 0.28, sw * 0.80, sh * 0.86], fill=(100, 210, 255, 16))
          halo = halo.filter(ImageFilter.GaussianBlur(radius=36)).resize((W, H), Image.Resampling.BICUBIC)
          return Image.alpha_composite(comp, halo)

      def draw_glass_card(base, box, radius=28, fill_alpha=158, border_alpha=56, sheen=True, shadow_alpha=135):
          x0, y0, x1, y1 = box
          cw, ch = x1 - x0, y1 - y0

          # Soft outer drop shadow
          pad = 64
          sh_img = Image.new("RGBA", (cw + pad * 2, ch + pad * 2), (0, 0, 0, 0))
          ImageDraw.Draw(sh_img).rounded_rectangle(
              [pad, pad + 18, pad + cw, pad + ch + 18],
              radius=radius,
              fill=(0, 0, 0, shadow_alpha),
          )
          sh_img = sh_img.filter(ImageFilter.GaussianBlur(radius=28))
          base.alpha_composite(sh_img, (x0 - pad, y0 - pad))

          # Frosted translucent dark glass body (4x mask not needed for large blur; 2x gives crisp corners)
          s = 2
          card = Image.new("RGBA", (cw * s, ch * s), (0, 0, 0, 0))
          cd = ImageDraw.Draw(card)
          cd.rounded_rectangle(
              [2, 2, cw * s - 3, ch * s - 3],
              radius=radius * s,
              fill=(24, 25, 32, fill_alpha),
              outline=(255, 255, 255, border_alpha),
              width=s,
          )
          # Delicate inner top specular highlight line (classic macOS glass edge)
          if sheen:
              cd.line(
                  [radius * s, 4, (cw - radius) * s, 4],
                  fill=(255, 255, 255, 78),
                  width=s,
              )
          card_small = card.resize((cw, ch), Image.Resampling.LANCZOS)
          base.alpha_composite(card_small, (x0, y0))

      def draw_padlock(draw, cx, cy, size, color):
          # Clean vector padlock glyph drawn directly for razor sharpness
          s = size
          body_w, body_h = int(s * 0.72), int(s * 0.52)
          bx0, bx1 = cx - body_w // 2, cx + body_w // 2
          by0, by1 = cy - int(s * 0.06), cy - int(s * 0.06) + body_h
          shackle_w = int(body_w * 0.62)
          sh_r = shackle_w // 2
          draw.arc(
              [cx - sh_r, by0 - int(s * 0.36), cx + sh_r, by0 + int(s * 0.16)],
              start=180, end=360, fill=color, width=max(3, s // 11),
          )
          draw.rounded_rectangle([bx0, by0, bx1, by1], radius=max(4, s // 10), fill=color)
          # Subtle keyhole cut
          kh_r = max(2, s // 14)
          kh_cy = (by0 + by1) // 2 - 2
          draw.ellipse([cx - kh_r, kh_cy - kh_r, cx + kh_r, kh_cy + kh_r], fill=(24, 25, 32, 235))
          draw.rectangle([cx - max(1, kh_r // 2), kh_cy, cx + max(1, kh_r // 2), kh_cy + kh_r + 4], fill=(24, 25, 32, 235))

      def draw_traffic_lights(draw, x, y):
          # Subtle macOS window dots (muted glass aesthetic)
          cols = [(255, 95, 86, 220), (255, 189, 46, 220), (39, 201, 63, 220)]
          for i, col in enumerate(cols):
              cx = x + i * 22
              draw.ellipse([cx - 6, y - 6, cx + 6, y + 6], fill=col)

      logo_src = Image.open(os.environ["nixLogo"]).convert("RGBA")
      f_title = load_font(os.environ["interFont"], 26)
      f_sub = load_font(os.environ["interFont"], 14)
      f_hint = load_font(os.environ["monoFont"], 13)
      f_badge = load_font(os.environ["monoFont"], 12)

      # =====================================================================
      # 1. REGREET LOGIN BACKGROUND (pre-blurred frosted Sequoia atmosphere)
      # =====================================================================
      regreet_bg = make_base_backdrop(blur_radius=30, dim_center=48, dim_edge=155)
      # Subtle top NixOS emblem mark
      rg_logo = logo_src.resize((28, 28), Image.Resampling.LANCZOS)
      regreet_bg.alpha_composite(rg_logo, (36, 28))
      rg_draw = ImageDraw.Draw(regreet_bg)
      rg_draw.text((74, 34), f"{hostname}  ·  NixOS 26.11", font=f_sub, fill=(242, 242, 247, 175))
      regreet_bg.convert("RGB").save(f"{out}/regreet/background.png", "PNG", optimize=True)

      # =====================================================================
      # 2. GRUB 2 BOOT MENU ASSETS (1920x1080 macOS Sequoia Dark Glass card)
      # =====================================================================
      grub_bg = make_base_backdrop(blur_radius=28, dim_center=62, dim_edge=172)
      # Card geometry (referenced identically in grub theme.txt!)
      gx0, gy0, gx1, gy1 = 560, 260, 1360, 770
      draw_glass_card(grub_bg, (gx0, gy0, gx1, gy1), radius=28, fill_alpha=162, border_alpha=62, sheen=True)

      gd = ImageDraw.Draw(grub_bg)
      # Window titlebar row inside card
      draw_traffic_lights(gd, gx0 + 34, gy0 + 32)
      gd.text((gx1 - 150, gy0 + 24), "UEFI · SECURE", font=f_badge, fill=(152, 152, 157, 195))
      # Subtle divider line below card titlebar
      gd.line([gx0 + 28, gy0 + 62, gx1 - 28, gy0 + 62], fill=(255, 255, 255, 26), width=1)

      # NixOS snowflake emblem + title centered above menu list
      g_logo = logo_src.resize((52, 52), Image.Resampling.LANCZOS)
      grub_bg.alpha_composite(g_logo, (gx0 + 40, gy0 + 82))
      gd.text((gx0 + 108, gy0 + 82), "NixOS", font=f_title, fill=(242, 242, 247, 255))
      gd.text((gx0 + 108, gy0 + 114), f"{hostname}  ·  Select a generation to boot", font=f_sub, fill=(168, 168, 176, 230))

      # Bottom frosted key-hint capsule
      hx0, hy0, hx1, hy1 = 640, 880, 1280, 926
      draw_glass_card(grub_bg, (hx0, hy0, hx1, hy1), radius=23, fill_alpha=128, border_alpha=42, sheen=False, shadow_alpha=70)
      gd = ImageDraw.Draw(grub_bg)
      hint_text = "↑ ↓  Navigate     Enter  Boot     E  Edit     C  Console"
      bbox = gd.textbbox((0, 0), hint_text, font=f_hint)
      tw = bbox[2] - bbox[0]
      gd.text(((hx0 + hx1 - tw) // 2, hy0 + 15), hint_text, font=f_hint, fill=(229, 229, 234, 210))

      grub_bg.convert("RGB").save(f"{out}/grub/background.png", "PNG", optimize=True)

      # GRUB 9-slice rounded selection highlight pill (Sequoia Blue glass)
      s = 4
      sw, sh = 48 * s, 46 * s
      sel = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
      sd = ImageDraw.Draw(sel)
      sd.rounded_rectangle([0, 0, sw - 1, sh - 1], radius=12 * s, fill=(10, 132, 255, 228), outline=(120, 200, 255, 165), width=s)
      sel_img = sel.resize((48, 46), Image.Resampling.LANCZOS)
      sel_img.crop((0, 0, 14, 46)).save(f"{out}/grub/select_w.png", "PNG")
      sel_img.crop((14, 0, 34, 46)).save(f"{out}/grub/select_c.png", "PNG")
      sel_img.crop((34, 0, 48, 46)).save(f"{out}/grub/select_e.png", "PNG")

      # GRUB subtle progress countdown track & fill (3-slice horizontal)
      pw, ph = 32 * s, 8 * s
      tr = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
      ImageDraw.Draw(tr).rounded_rectangle([0, 0, pw - 1, ph - 1], radius=4 * s, fill=(255, 255, 255, 38))
      tr_img = tr.resize((32, 8), Image.Resampling.LANCZOS)
      tr_img.crop((0, 0, 8, 8)).save(f"{out}/grub/progress_bar_w.png", "PNG")
      tr_img.crop((8, 0, 24, 8)).save(f"{out}/grub/progress_bar_c.png", "PNG")
      tr_img.crop((24, 0, 32, 8)).save(f"{out}/grub/progress_bar_e.png", "PNG")

      pf = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
      ImageDraw.Draw(pf).rounded_rectangle([0, 0, pw - 1, ph - 1], radius=4 * s, fill=(10, 132, 255, 255))
      pf_img = pf.resize((32, 8), Image.Resampling.LANCZOS)
      pf_img.crop((0, 0, 8, 8)).save(f"{out}/grub/progress_highlight_w.png", "PNG")
      pf_img.crop((8, 0, 24, 8)).save(f"{out}/grub/progress_highlight_c.png", "PNG")
      pf_img.crop((24, 0, 32, 8)).save(f"{out}/grub/progress_highlight_e.png", "PNG")

      # =====================================================================
      # 3. PLYMOUTH LUKS2 & BOOT SPLASH ASSETS (Frosted Lock Card)
      # =====================================================================
      ply_bg = make_base_backdrop(blur_radius=26, dim_center=58, dim_edge=168)
      ply_bg.convert("RGB").save(f"{out}/plymouth/background.png", "PNG", optimize=True)

      # Frosted dark glass lock card (520x316, transparent background for Plymouth Sprite)
      cw, ch = 520, 316
      pad = 48
      card_canvas = Image.new("RGBA", (cw + pad * 2, ch + pad * 2), (0, 0, 0, 0))
      draw_glass_card(card_canvas, (pad, pad, pad + cw, pad + ch), radius=28, fill_alpha=168, border_alpha=64, sheen=True, shadow_alpha=155)
      cd = ImageDraw.Draw(card_canvas)
      draw_traffic_lights(cd, pad + 32, pad + 30)

      # Circular frosted avatar ring + crisp padlock glyph centered near top of card
      rcx, rcy = pad + cw // 2, pad + 88
      ring_s = 4
      ring = Image.new("RGBA", (84 * ring_s, 84 * ring_s), (0, 0, 0, 0))
      rd = ImageDraw.Draw(ring)
      rd.ellipse([4, 4, 84 * ring_s - 5, 84 * ring_s - 5], fill=(255, 255, 255, 26), outline=(255, 255, 255, 72), width=ring_s)
      draw_padlock(rd, 42 * ring_s, 44 * ring_s, 36 * ring_s, (242, 242, 247, 245))
      card_canvas.alpha_composite(ring.resize((84, 84), Image.Resampling.LANCZOS), (rcx - 42, rcy - 42))

      # Card title & subtitle
      t_txt = hostname
      tb = cd.textbbox((0, 0), t_txt, font=f_title)
      cd.text((rcx - (tb[2] - tb[0]) // 2, pad + 144), t_txt, font=f_title, fill=(242, 242, 247, 255))
      s_txt = "Disk Encryption  ·  LUKS2"
      sb = cd.textbbox((0, 0), s_txt, font=f_sub)
      cd.text((rcx - (sb[2] - sb[0]) // 2, pad + 178), s_txt, font=f_sub, fill=(168, 168, 176, 235))
      card_canvas.save(f"{out}/plymouth/lock-card.png", "PNG")

      # Crisp white NixOS snowflake logo for normal boot progress (88x88)
      logo_src.resize((88, 88), Image.Resampling.LANCZOS).save(f"{out}/plymouth/logo.png", "PNG")

      # Frosted dark glass LUKS password capsule with Sequoia Blue focus ring (396x48)
      bpw, bph = 396 * s, 48 * s
      pill = Image.new("RGBA", (bpw, bph), (0, 0, 0, 0))
      ImageDraw.Draw(pill).rounded_rectangle(
          [2, 2, bpw - 3, bph - 3],
          radius=14 * s,
          fill=(16, 17, 24, 212),
          outline=(10, 132, 255, 225),
          width=int(1.5 * s),
      )
      pill.resize((396, 48), Image.Resampling.LANCZOS).save(f"{out}/plymouth/password-box.png", "PNG")

      # Crisp glowing password dot bullet (10x10)
      bul = Image.new("RGBA", (12 * s, 12 * s), (0, 0, 0, 0))
      ImageDraw.Draw(bul).ellipse([2 * s, 2 * s, 10 * s - 1, 10 * s - 1], fill=(242, 242, 247, 255))
      bul.resize((12, 12), Image.Resampling.LANCZOS).save(f"{out}/plymouth/bullet.png", "PNG")

      # Sleek boot progress track & Sequoia Blue fill (260x6)
      tw, th = 260 * s, 6 * s
      ptr = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
      ImageDraw.Draw(ptr).rounded_rectangle([0, 0, tw - 1, th - 1], radius=3 * s, fill=(255, 255, 255, 42))
      ptr.resize((260, 6), Image.Resampling.LANCZOS).save(f"{out}/plymouth/progress-track.png", "PNG")

      pfl = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
      ImageDraw.Draw(pfl).rounded_rectangle([0, 0, tw - 1, th - 1], radius=3 * s, fill=(10, 132, 255, 255))
      pfl.resize((260, 6), Image.Resampling.LANCZOS).save(f"{out}/plymouth/progress-fill.png", "PNG")
      PY
    '';

  # GRUB 2 UEFI Theme Package (compiled PF2 fonts + macOS Sequoia Dark Glass layout)
  sequoiaGrubTheme = pkgs.runCommand "grub-theme-sequoia-dark"
    { nativeBuildInputs = [ pkgs.grub2_efi ]; }
    ''
      mkdir -p "$out"
      cp ${sequoiaBootAssets}/grub/*.png "$out/"

      grub-mkfont -s 16 -o "$out/font-16.pf2" ${monoRegTtf}
      grub-mkfont -s 14 -o "$out/font-14.pf2" ${monoRegTtf}
      grub-mkfont -s 18 -o "$out/font-18.pf2" ${monoBoldTtf}

      cat > "$out/theme.txt" <<'EOF'
      # macOS Sequoia Dark Glass GRUB 2 Theme (1920x1080)
      title-text: ""
      desktop-image: "background.png"
      desktop-image-scale-method: "crop"
      desktop-color: "#0e0f16"
      terminal-font: "JetBrainsMono Nerd Font Regular 14"
      terminal-left: "0"
      terminal-top: "0"
      terminal-width: "100%"
      terminal-height: "100%"
      terminal-border: "0"

      # Boot entries cleanly positioned inside the centered frosted glass card (560,260 -> 1360,770)
      + boot_menu {
        left = 598
        top = 418
        width = 724
        height = 286
        item_font = "JetBrainsMono Nerd Font Regular 16"
        item_color = "#d1d1d6"
        selected_item_font = "JetBrainsMono Nerd Font Bold 18"
        selected_item_color = "#ffffff"
        item_height = 46
        item_padding = 16
        item_spacing = 8
        item_icon_space = 12
        icon_width = 0
        icon_height = 0
        selected_item_pixmap_style = "select_*.png"
        scrollbar = false
      }

      # Sleek rounded Sequoia Blue countdown bar near bottom of card
      + progress_bar {
        id = "__timeout__"
        left = 602
        top = 730
        width = 716
        height = 8
        fg_color = "#0a84ff"
        bg_color = "#2a2b34"
        border_color = "#00000000"
        text = ""
        bar_style = "progress_bar_*.png"
        highlight_style = "progress_highlight_*.png"
      }

      # Subtle countdown label above bar right corner
      + label {
        left = 602
        top = 706
        width = 716
        height = 20
        align = "right"
        color = "#98989d"
        font = "JetBrainsMono Nerd Font Regular 14"
        text = "Auto-boot in %d s"
        id = "__timeout__"
      }
      EOF
    '';

  # Plymouth LUKS2 & Silent Boot Theme Package
  sequoiaPlymouthTheme = pkgs.runCommand "plymouth-theme-sequoia-dark" { } ''
    dir="$out/share/plymouth/themes/sequoia-dark"
    mkdir -p "$dir"
    cp ${sequoiaBootAssets}/plymouth/*.png "$dir/"

    cat > "$dir/sequoia-dark.plymouth" <<EOF
    [Plymouth Theme]
    Name=Sequoia Dark Glass
    Description=macOS Sequoia Dark Glass LUKS2 & boot splash theme for hp255g9
    ModuleName=script

    [script]
    ImageDir=$dir
    ScriptFile=$dir/sequoia-dark.script
    EOF

    cat > "$dir/sequoia-dark.script" <<'EOF'
    // macOS Sequoia Dark Glass Plymouth theme (frosted lock card + LUKS2 prompt + boot progress)
    Window.SetBackgroundTopColor(0.055, 0.059, 0.086);
    Window.SetBackgroundBottomColor(0.055, 0.059, 0.086);

    screen_w = Window.GetWidth();
    screen_h = Window.GetHeight();
    cx = screen_w / 2;
    cy = screen_h / 2;

    bg_raw = Image("background.png");
    bg_sprite = Sprite(bg_raw.Scale(screen_w, screen_h));
    bg_sprite.SetPosition(0, 0, -100);

    // Normal boot logo + sleek progress bar
    logo_img = Image("logo.png");
    logo_sprite = Sprite(logo_img);
    logo_sprite.SetPosition(cx - logo_img.GetWidth() / 2, cy - 88, 10);

    track_img = Image("progress-track.png");
    fill_raw = Image("progress-fill.png");
    track_sprite = Sprite(track_img);
    track_sprite.SetPosition(cx - track_img.GetWidth() / 2, cy + 32, 10);
    fill_sprite = Sprite();
    fill_sprite.SetPosition(cx - track_img.GetWidth() / 2, cy + 32, 11);

    // Frosted dark glass LUKS2 lock card
    card_img = Image("lock-card.png");
    card_sprite = Sprite(card_img);
    card_sprite.SetPosition(cx - card_img.GetWidth() / 2, cy - card_img.GetHeight() / 2, 15);
    card_sprite.SetOpacity(0);

    // Focused password capsule inside lower part of lock card
    box_img = Image("password-box.png");
    box_y = cy + 28;
    box_sprite = Sprite(box_img);
    box_sprite.SetPosition(cx - box_img.GetWidth() / 2, box_y, 20);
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
    hint_img = Image.Text("Esc  ·  Boot Log", 0.65, 0.65, 0.70, 0.85, "Inter 11");
    hint_sprite = Sprite(hint_img);
    hint_sprite.SetPosition(cx - hint_img.GetWidth() / 2, screen_h - 46, 5);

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
        text = "Enter passphrase to unlock";
      }
      img = Image.Text(text, 0.82, 0.82, 0.86, 0.92, "Inter 11");
      prompt_sprite.SetImage(img);
      prompt_sprite.SetPosition(cx - img.GetWidth() / 2, cy + 88, 25);
      prompt_sprite.SetOpacity(1);
    }

    fun update_capslock() {
      if (global.in_password == 1 && Plymouth.GetCapslockState()) {
        img = Image.Text("Caps Lock is on", 1.0, 0.84, 0.04, 1, "Inter 11");
        caps_sprite.SetImage(img);
        caps_sprite.SetPosition(cx - img.GetWidth() / 2, cy + 174, 25);
        caps_sprite.SetOpacity(1);
      } else {
        caps_sprite.SetOpacity(0);
      }
    }

    fun display_normal_callback() {
      global.in_password = 0;
      card_sprite.SetOpacity(0);
      box_sprite.SetOpacity(0);
      prompt_sprite.SetOpacity(0);
      caps_sprite.SetOpacity(0);
      hide_bullets();
      logo_sprite.SetOpacity(1);
      track_sprite.SetOpacity(1);
      fill_sprite.SetOpacity(1);
    }

    fun display_password_callback(prompt, bullets) {
      global.in_password = 1;
      logo_sprite.SetOpacity(0);
      track_sprite.SetOpacity(0);
      fill_sprite.SetOpacity(0);
      card_sprite.SetOpacity(1);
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
      bullet_y = box_y + (box_img.GetHeight() - bullet_img.GetHeight()) / 2;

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
      logo_sprite.SetOpacity(0);
      track_sprite.SetOpacity(0);
      fill_sprite.SetOpacity(0);
      hide_bullets();
      card_sprite.SetOpacity(1);
      box_sprite.SetOpacity(1);
      show_prompt(prompt);
      if (entry != "" && entry != NULL) {
        e_img = Image.Text(entry, 0.95, 0.95, 0.97, 1, "Inter 12");
        message_sprite.SetImage(e_img);
        message_sprite.SetPosition(cx - e_img.GetWidth() / 2, box_y + 14, 25);
        message_sprite.SetOpacity(1);
      }
    }

    fun display_message_callback(text) {
      if (text == "" || text == NULL) {
        message_sprite.SetOpacity(0);
        return;
      }
      m_img = Image.Text(text, 1.0, 0.62, 0.60, 1, "Inter 11");
      message_sprite.SetImage(m_img);
      message_sprite.SetPosition(cx - m_img.GetWidth() / 2, cy + 206, 25);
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
      card_sprite.SetOpacity(0);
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
  # 1. GRUB 2 UEFI BOOT MENU — MACOS SEQUOIA DARK GLASS (1920x1080)
  # Replaces plain-text systemd-boot; unencrypted 1 GiB ESP needs no cryptodisk.
  # ---------------------------------------------------------------------------
  boot.loader = {
    timeout = 3;
    systemd-boot.enable = lib.mkForce false;
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      configurationLimit = 5;
      gfxmodeEfi = "1920x1080,auto";
      gfxpayloadEfi = "keep";
      useOSProber = false;
      theme = sequoiaGrubTheme;
    };
  };

  # ---------------------------------------------------------------------------
  # 2. SILENT FLICKER-FREE BOOT + SEQUOIA DARK GLASS PLYMOUTH LUKS2 CARD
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
    font = interVarTtf;
  };

  # ---------------------------------------------------------------------------
  # 3. REGREET (GTK4) + CAGE — MACOS SEQUOIA LIQUID GLASS LOGIN SCREEN
  # Uses pre-blurred frosted backdrop (never paints opaque solid color over wallpaper).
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
        path = "${sequoiaBootAssets}/regreet/background.png";
        fit = "Cover";
      };
      GTK = {
        application_prefer_dark_theme = true;
      };
      appearance = {
        greeting_msg = "Welcome back";
      };
      widget.clock = {
        format = "%A, %B %d%n%H:%M";
        resolution = "1s";
        timezone = userConfig.timeZone;
        justification = "center";
        halign = "center";
        valign = "top";
      };
      commands = {
        reboot = [ "systemctl" "reboot" ];
        poweroff = [ "systemctl" "poweroff" ];
      };
    };

    extraCss = ''
      /* macOS Sequoia Liquid Glass theme layered cleanly over WhiteSur-Dark GTK4 */
      window,
      window.background {
        background-color: transparent;
        color: #f2f2f7;
        font-family: "Inter", "JetBrainsMono Nerd Font", sans-serif;
      }

      /* Large macOS Lock Screen clock typography */
      label.clock,
      #clock {
        color: rgba(242, 242, 247, 0.96);
        font-size: 32px;
        font-weight: 600;
        text-shadow: 0 6px 24px rgba(0, 0, 0, 0.55);
        margin-top: 42px;
      }

      /* Frosted translucent glass login card */
      frame.background,
      frame > border,
      frame {
        background-color: rgba(24, 25, 32, 0.58);
        border: 1px solid rgba(255, 255, 255, 0.18);
        border-radius: 22px;
        padding: 26px 32px;
        box-shadow: 0 28px 64px rgba(0, 0, 0, 0.58),
                    inset 0 1px 0 rgba(255, 255, 255, 0.22);
      }

      label {
        color: rgba(242, 242, 247, 0.94);
        text-shadow: 0 1px 3px rgba(0, 0, 0, 0.35);
      }

      entry,
      passwordentry,
      combobox button,
      dropdown button {
        background-color: rgba(255, 255, 255, 0.10);
        color: #ffffff;
        border: 1px solid rgba(255, 255, 255, 0.16);
        border-radius: 12px;
        padding: 8px 14px;
        min-height: 40px;
        box-shadow: inset 0 1px 3px rgba(0, 0, 0, 0.20);
      }

      entry:focus-within,
      entry:focus,
      passwordentry:focus-within {
        background-color: rgba(255, 255, 255, 0.14);
        border-color: #0a84ff;
        box-shadow: 0 0 0 3px rgba(10, 132, 255, 0.35);
      }

      button {
        background-color: rgba(255, 255, 255, 0.11);
        color: #f2f2f7;
        border: 1px solid rgba(255, 255, 255, 0.16);
        border-radius: 12px;
        padding: 8px 18px;
        font-weight: 500;
        transition: all 150ms ease;
      }

      button:hover {
        background-color: rgba(255, 255, 255, 0.20);
        border-color: rgba(255, 255, 255, 0.26);
      }

      button.suggested-action {
        background-color: #0a84ff;
        border-color: rgba(120, 200, 255, 0.55);
        color: #ffffff;
        font-weight: 600;
        box-shadow: 0 8px 20px rgba(10, 132, 255, 0.38);
      }

      button.suggested-action:hover {
        background-color: #2b95ff;
      }

      button.destructive-action {
        background-color: rgba(255, 69, 58, 0.20);
        border-color: rgba(255, 69, 58, 0.38);
        color: #ff9f9a;
      }

      button.destructive-action:hover {
        background-color: rgba(255, 69, 58, 0.45);
        color: #ffffff;
      }

      popover contents,
      popover.menu contents {
        background-color: rgba(24, 25, 32, 0.94);
        border: 1px solid rgba(255, 255, 255, 0.16);
        border-radius: 14px;
        box-shadow: 0 18px 40px rgba(0, 0, 0, 0.55);
        padding: 6px;
      }

      popover modelbutton {
        border-radius: 8px;
        padding: 6px 10px;
      }

      popover modelbutton:hover {
        background-color: #0a84ff;
        color: #ffffff;
      }
    '';
  };
}
