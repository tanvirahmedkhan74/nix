---
name: local-ai-llama-vulkan
description: >-
  Configures local HuggingFace GGUF LLM inference via llama-swap and
  llama-cpp-vulkan on Radeon Vega 7 (gfx90c), adds/swaps models, tests the
  localhost OpenAI-compatible API, manages programs.nix-ld for CLI coding agents
  and uv/PyPI wheels, and handles rootless Podman. Use this skill when editing
  modules/ai-local.nix, Zed local models, install-ai-tools, or troubleshooting
  local LLM loading/performance.
---

# Local AI (`llama-swap` + Vulkan) & Agent Runtimes (`hp255g9`)

Local inference runs **Mesa RADV Vulkan (`pkgs.llama-cpp-vulkan`)** behind **`services.llama-swap`** on `http://127.0.0.1:8080/v1` (strictly loopback-only, `openFirewall = false`).

## Non-Negotiable AI & Memory Invariants

1. **Use Vulkan (`llama-cpp-vulkan`), never ROCm:** `gfx90c` is unsupported by ROCm and ROCm wastes gigabytes on the 256 GB SSD.
2. **Keep 16 GB RAM budget realistic:** With `10 GiB` dynamic GTT and ~35–42 GB/s DDR4-3200 bandwidth, keep daily models **under ~6 GB (`Q4_K_M` or `IQ4_XS`)**:
   - Tier 1 fast/vision: `1.5B–4B Q4_K_M` (~16–26 tok/s)
   - Tier 2 reasoning/coding: `7B–9B Q4_K_M` (~7–11 tok/s)
   - Embeddings: tiny models (`nomic-embed-text-v1.5 Q8_0`)
3. **Keep `globalTTL = 300`:** Auto-unloads idle models after 5 minutes (0 GB idle RAM, 0 W idle iGPU draw).
4. **Always pass `-ngl 99 --ctx-size 16384 -fa on -ctk q8_0 -ctv q8_0 --jinja`** (or smaller ctx for embeddings) and escape `llama-swap` port as `''${PORT}` inside Nix `'' ... ''` strings.
5. **Keep static `llama-swap` user & NOCOW wiring:**
   - `DynamicUser = lib.mkForce false`
   - `User/Group = lib.mkForce "llama-swap"`, `SupplementaryGroups = [ "render" "video" ]`
   - `PrivateDevices = lib.mkForce false` (required for `/dev/dri/renderD128` Vulkan access)
   - `systemd.services.llama-swap.environment` as an **attrset** (`HOME`, `LLAMA_CACHE`, `XDG_CACHE_HOME`) so upstream env vars merge cleanly.
   - Weights live under `/var/lib/llama-swap/models` (`+C` NOCOW via `tmpfiles.rules`).
6. **Keep `programs.nix-ld.enable = true`:** Removing it breaks `claude-code`, `codex`, `gemini-cli`, `opencode`, and scientific Python wheels installed via `uv`.

## Safe Recipe: Adding or Changing a Model

1. Verify the exact HuggingFace repo ID and quant tag exist before editing.
2. Edit `services.llama-swap.settings.models` in `modules/ai-local.nix`:
   ```nix
   "my-model" = {
     aliases = [ "short-alias" ];
     cmd = ''
       ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
         -hf org/repo-GGUF:Q4_K_M \
         -ngl 99 --ctx-size 16384 \
         -fa on -ctk q8_0 -ctv q8_0 --jinja
     '';
   };
   ```
3. Optionally mirror the model ID in `xdg.configFile."zed/settings.json"` and `xdg.configFile."opencode/opencode.json"` inside `home/home.nix`.
4. Validate & apply: `nix eval` → `rebuild` → test with `curl http://127.0.0.1:8080/v1/models`.
5. For one-off model tests without editing NixOS: `hf-run org/repo-GGUF:Q4_K_M` (runs on port `8081`).

## Updating CLI Coding Agents & PDF Parsers

Run `install-ai-tools` (defined in `modules/academic-dev.nix`) to update `docling`, `pymupdf4llm`, `aider-chat` (via `uv` with `--torch-backend=cpu`), and `claude-code`, `codex`, `gemini-cli`, `opencode-ai` (via `npm` into `~/.local/npm-global`). Keep fast-moving agents out of `nixpkgs` so weekly updates take seconds.

To point any OpenAI-compatible CLI agent at local Vulkan inference:
```bash
local-ai aider --model openai/qwen2.5-coder-7b
# expands to: OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=local ...
```

## Diagnostics

```bash
systemctl status llama-swap --no-pager
journalctl -u llama-swap -n 80 --no-pager
curl -s http://127.0.0.1:8080/v1/models | jq .
amdgpu_top                      # Watch GTT/VRAM allocation during load
lsattr -d /var/lib/llama-swap/models
```

For rootless containers, use `podman` (`virtualisation.podman.enable = true`, zero idle daemon, `dockerCompat = false`).
