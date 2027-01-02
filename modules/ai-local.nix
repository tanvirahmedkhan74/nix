# Local HuggingFace GGUF Inference (Vulkan RADV on Radeon Vega 7 gfx90c)
# + nix-ld compatibility for dynamic coding agent binaries & Python wheels
{ config, pkgs, lib, ... }:

let
  llamaServer = "${pkgs.llama-cpp-vulkan}/bin/llama-server";

  # Shared resource-safe llama-server flags for 16 GB dual-channel UMA + Vega 7 (gfx90c):
  # - -np 1: single slot (no hidden KV cache multiplication; serialized single-user GPU access)
  # - --cache-ram 512: cap host-RAM prompt cache at 512 MiB (default is 8192 MiB / 8 GiB!)
  # - --ctx-checkpoints 4: cap per-slot checkpoints (default is 32)
  # - --timeout 180: abort stuck HTTP requests in 3 min (default is 3600 s / 1 hour)
  commonChatFlags = "-ngl 99 --ctx-size 16384 -np 1 -fa on -ctk q8_0 -ctv q8_0 --cache-ram 512 --ctx-checkpoints 4 --timeout 180 --jinja";

  # Quick helper to pull/test any arbitrary HuggingFace GGUF on demand:
  # Usage: hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M
  hfRun = pkgs.writeShellScriptBin "hf-run" ''
    if [ -z "$1" ]; then
      echo "Usage: hf-run <org/repo-GGUF:quant> [ctx-size]"
      echo "Example: hf-run unsloth/Qwen3-4B-GGUF:Q4_K_M 16384"
      exit 1
    fi
    ctx="''${2:-16384}"
    # Unload llama-swap first so two multi-GB models never collide in 16 GB UMA RAM
    if ${pkgs.curl}/bin/curl -sf --max-time 3 http://127.0.0.1:8080/unload >/dev/null 2>&1; then
      echo "Unloaded active llama-swap model to free RAM/GTT."
      sleep 1
    fi
    exec ${llamaServer} \
      --host 127.0.0.1 --port 8081 \
      -hf "$1" \
      -ngl 99 --ctx-size "$ctx" -np 1 \
      -fa on -ctk q8_0 -ctv q8_0 \
      --cache-ram 512 --ctx-checkpoints 4 --timeout 180 --jinja
  '';

  # Interactive local AI launcher (OpenCode TUI pre-wired to llama-swap Vulkan server):
  # - `local-ai`                 -> opens OpenCode TUI with /models fuzzy picker & / commands
  # - `local-ai --status`        -> shows live loaded/unloaded models without loading any model
  # - `local-ai --unload`        -> immediately frees active model RAM/GTT
  # - `local-ai <cmd> [args...]` -> runs any OpenAI-compatible CLI agent against 127.0.0.1:8080/v1
  localAi = pkgs.writeShellScriptBin "local-ai" ''
    set -euo pipefail
    export OPENAI_BASE_URL="http://127.0.0.1:8080/v1"
    export OPENAI_API_KEY="local"

    case "''${1:-}" in
      --unload)
        if ${pkgs.curl}/bin/curl -sf --max-time 5 http://127.0.0.1:8080/unload >/dev/null; then
          echo "Unloaded active local model (RAM/GTT freed)."
        else
          echo "llama-swap is not responding at http://127.0.0.1:8080" >&2
          exit 1
        fi
        exit 0
        ;;
      --status)
        echo "llama-swap: $(systemctl is-active llama-swap 2>/dev/null || echo inactive)"
        echo "earlyoom:   $(systemctl is-active earlyoom 2>/dev/null || echo inactive)"
        if running=$(${pkgs.curl}/bin/curl -sf --max-time 2 http://127.0.0.1:8080/running); then
          echo "Running:    $running"
          ${pkgs.curl}/bin/curl -sf --max-time 2 http://127.0.0.1:8080/v1/models \
            | ${pkgs.jq}/bin/jq -r '.data[] | "  - \(.id): \(.status.value)"'
        else
          echo "llama-swap API not responding at http://127.0.0.1:8080" >&2
          exit 1
        fi
        exit 0
        ;;
    esac

    if [ "$#" -gt 0 ] && [ ! -d "$1" ] && [[ "$1" != -* ]]; then
      exec "$@"
    fi

    if ! command -v opencode >/dev/null 2>&1; then
      echo "opencode not found. Run: install-ai-tools" >&2
      exit 1
    fi

    if ! ${pkgs.curl}/bin/curl -sf --max-time 1 http://127.0.0.1:8080/v1/models >/dev/null 2>&1; then
      echo "Warning: llama-swap is not responding at http://127.0.0.1:8080 (check: systemctl status llama-swap)" >&2
    fi

    has_model_or_session=0
    for arg in "$@"; do
      case "$arg" in
        -m|--model|--model=*|-c|--continue|-s|--session|--session=*)
          has_model_or_session=1
          break
          ;;
      esac
    done

    if [ "$has_model_or_session" -eq 0 ]; then
      exec opencode --model local/qwen3-4b "$@"
    else
      exec opencode "$@"
    fi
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
      globalTTL = 300;          # Auto-unload after 5 minutes idle
      healthCheckTimeout = 300; # Allow slow Wi-Fi first-time HF GGUF pulls (still fails fast on crash)

      models = {
        # Tier 1: Ultra-snappy everyday writing, LaTeX/Typst fixes & quick coding (~2.8 GB, ~16-26 tok/s)
        "qwen3-4b" = {
          aliases = [ "fast" "qwen3:4b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf unsloth/Qwen3-4B-GGUF:Q4_K_M \
              ${commonChatFlags}
          '';
        };

        # Tier 1 Multimodal: Reads charts, plots, math diagrams & figures locally (~3.0 GB)
        "gemma3-4b" = {
          aliases = [ "vision" "gemma3:4b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf ggml-org/gemma-3-4b-it-GGUF:Q4_K_M \
              ${commonChatFlags}
          '';
        };

        # Tier 2: Deep local reasoning / private unpublished PhD drafts (~5.5 GB, ~7-11 tok/s)
        "qwen3-8b" = {
          aliases = [ "reason" "qwen3:8b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf unsloth/Qwen3-8B-GGUF:Q4_K_M \
              ${commonChatFlags}
          '';
        };

        # Tier 2 Coding: Local offline code edits & LaTeX/Python scripting (~4.7 GB)
        "qwen2.5-coder-7b" = {
          aliases = [ "coder" "qwen-coder:7b" ];
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf Qwen/Qwen2.5-Coder-7B-Instruct-GGUF:Q4_K_M \
              ${commonChatFlags}
          '';
        };

        # Tier 3: Fast local embeddings for Zotero / PDF RAG (< 500 MB)
        "embed" = {
          aliases = [ "nomic-embed" ];
          ttl = 300;
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf nomic-ai/nomic-embed-text-v1.5-GGUF:Q8_0 \
              --embeddings -ngl 99 --ctx-size 8192 -np 1 --cache-ram 0 --timeout 60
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
      # Cgroup memory & hang failsafes (keep ~3 GiB reserved for Niri/Wayland desktop)
      MemoryHigh = "9500M";
      MemoryMax = "11500M";
      OOMPolicy = "continue"; # Keep llama-swap alive if a runaway llama-server child is OOM-killed
      TimeoutStopSec = "20s"; # Prevent a wedged Vulkan child from stalling stop/reboot
    };
  };

  # Unload any active GGUF model before suspend/lid-close to prevent Vega 7 Vulkan resume hangs
  systemd.services.llama-swap-pre-sleep = {
    description = "Unload active local LLM before suspend to avoid Vega 7 Vulkan resume hangs";
    before = [ "sleep.target" ];
    wantedBy = [ "sleep.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "-${pkgs.curl}/bin/curl -sf --max-time 5 http://127.0.0.1:8080/unload";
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
    localAi
  ];
}
