# Local HuggingFace GGUF Inference (Vulkan RADV on Radeon Vega 7 gfx90c)
# + nix-ld compatibility for dynamic coding agent binaries & Python wheels
{ config, pkgs, lib, ... }:

let
  llamaServer = "${pkgs.llama-cpp-vulkan}/bin/llama-server";

  # Quick helper to pull/test any arbitrary HuggingFace GGUF on demand:
  # Usage: hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M
  hfRun = pkgs.writeShellScriptBin "hf-run" ''
    if [ -z "$1" ]; then
      echo "Usage: hf-run <org/repo-GGUF:quant> [ctx-size]"
      echo "Example: hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M 16384"
      exit 1
    fi
    ctx="''${2:-16384}"
    exec ${llamaServer} \
      --host 127.0.0.1 --port 8081 \
      -hf "$1" \
      -ngl 99 --ctx-size "$ctx" \
      -fa on -ctk q8_0 -ctv q8_0 --jinja
  '';
in
{
  # ---------------------------------------------------------------------------
  # 1. DYNAMIC BINARY COMPATIBILITY (MANDATORY FOR CODING AGENTS & UV/PYPI)
  # ---------------------------------------------------------------------------
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib
      zlib
      zstd
      openssl
      curl
      expat
      glib
      nss
      nspr
      dbus
      alsa-lib
      libGL
      vulkan-loader
      libxkbcommon
      wayland
      libx11
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxrandr
      libxcb
      fontconfig
      freetype
      sqlite
      libffi
      readline
      bzip2
      xz
      openblas
    ];
  };

  # ---------------------------------------------------------------------------
  # 2. LOCAL HUGGINGFACE MODEL PROXY (llama-swap + llama-cpp-vulkan)
  # Single OpenAI-compatible API at http://127.0.0.1:8080/v1
  # Auto-loads requested HuggingFace GGUF on demand & unloads after 5 min idle
  # (0 GB idle RAM, 0 W idle iGPU draw — ideal for 16 GB Dual-Channel DDR4!)
  # ---------------------------------------------------------------------------
  services.llama-swap = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 8080;
    openFirewall = false;

    settings = {
      globalTTL = 300; # Auto-unload after 5 minutes idle

      models = {
        # Tier 1: Ultra-snappy everyday writing, LaTeX/Typst fixes & quick coding (~2.8 GB, ~16-26 tok/s)
        "qwen3-4b" = {
          aliases = [ "fast" "qwen3:4b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf unsloth/Qwen3-4B-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 \
              -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };

        # Tier 1 Multimodal: Reads charts, plots, math diagrams & figures locally (~3.0 GB)
        "gemma3-4b" = {
          aliases = [ "vision" "gemma3:4b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf ggml-org/gemma-3-4b-it-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 \
              -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };

        # Tier 2: Deep local reasoning / private unpublished PhD drafts (~5.5 GB, ~7-11 tok/s)
        "qwen3-8b" = {
          aliases = [ "reason" "qwen3:8b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf unsloth/Qwen3-8B-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 \
              -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };

        # Tier 2 Coding: Local offline code edits & LaTeX/Python scripting (~4.7 GB)
        "qwen2.5-coder-7b" = {
          aliases = [ "coder" "qwen-coder:7b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf Qwen/Qwen2.5-Coder-7B-Instruct-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 \
              -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };

        # Tier 3: Fast local embeddings for Zotero / PDF RAG (< 500 MB)
        "embed" = {
          aliases = [ "nomic-embed" ];
          ttl = 600;
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf nomic-ai/nomic-embed-text-v1.5-GGUF:Q8_0 \
              --embeddings -ngl 99 --ctx-size 8192
          '';
        };
      };
    };
  };

  # Static service user so /var/lib/llama-swap (dedicated Btrfs subvolume) never hits
  # systemd DynamicUser bind-mount conflicts and cleanly owns the NOCOW (+C) models folder.
  users.users.llama-swap = {
    isSystemUser = true;
    group = "llama-swap";
    home = "/var/lib/llama-swap";
    extraGroups = [ "render" "video" ];
  };
  users.groups.llama-swap = { };

  # Mark ONLY /var/lib/llama-swap/models as Btrfs NOCOW (+C):
  # keeps compress=zstd:1 on /, /nix, /home while avoiding CoW/compression on multi-GB GGUF files
  systemd.tmpfiles.rules = [
    "d /var/lib/llama-swap 0750 llama-swap llama-swap -"
    "d /var/lib/llama-swap/.cache 0750 llama-swap llama-swap -"
    "d /var/lib/llama-swap/models 0750 llama-swap llama-swap -"
    "h /var/lib/llama-swap/models - - - - +C"
  ];

  # Ensure llama-swap runs as static user with full /dev/dri/renderD128 Vulkan access
  systemd.services.llama-swap = {
    environment = {
      HOME = lib.mkForce "/var/lib/llama-swap";
      LLAMA_CACHE = lib.mkForce "/var/lib/llama-swap/models";
      XDG_CACHE_HOME = lib.mkForce "/var/lib/llama-swap/.cache";
    };
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = lib.mkForce "llama-swap";
      Group = lib.mkForce "llama-swap";
      SupplementaryGroups = [ "render" "video" ];
      PrivateDevices = lib.mkForce false;
      ReadWritePaths = [ "/var/lib/llama-swap" ];
    };
  };

  # ---------------------------------------------------------------------------
  # 3. OPTIONAL ROOTLESS CONTAINERS (Podman — zero idle daemon, no Docker SSD bloat)
  # ---------------------------------------------------------------------------
  virtualisation.podman = {
    enable = true;
    dockerCompat = false;
    defaultNetwork.settings.dns_enabled = true;
  };

  environment.systemPackages = with pkgs; [
    llama-cpp-vulkan
    hfRun
  ];
}
