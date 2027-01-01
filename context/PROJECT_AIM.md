# Project Aim & Design Philosophy

## Owner & Core Mission
- **Owner:** Tanvir Ahmed Khan (`tanvir`, `tanvirahmedkhan74@gmail.com`, `Asia/Dhaka`)
- **Primary Role:** PhD / academic scientific researcher & developer using AI coding agents, reproducible research pipelines, realtime native academic writing, and local HuggingFace LLMs on bare-metal Linux.

## Core Workloads
1. **AI Coding Agents (Hybrid Cloud + Local):**
   - Heavy multi-file autonomous coding & deep literature synthesis run via frontier cloud CLI agents (`claude-code`, `codex`, `gemini-cli`, `opencode`, `aider`) — zero local thermal/VRAM pressure.
   - Fast-moving CLI agents & PDF-to-Markdown tools (`docling`, `pymupdf4llm`) are managed via `uv` and `npm` (`~/.local/bin`, `~/.local/npm-global/bin`) via the `install-ai-tools` helper rather than pinned inside slow-moving NixOS stable channels, supported seamlessly by `programs.nix-ld`.
2. **Local HuggingFace Model Loading & Inference:**
   - One-command direct HuggingFace GGUF loading (`-hf org/repo:quant`) accelerated via **Mesa RADV Vulkan (`llama-cpp-vulkan`)** behind **`services.llama-swap`** (`http://127.0.0.1:8080/v1`).
   - Strict **zero-idle-footprint** policy: `globalTTL = 300` automatically unloads idle models after 5 minutes so RAM stays free and the laptop stays cool.
   - Sweet spot on 16 GB dual-channel DDR4-3200: 1.5B–4B Q4_K_M (~16–26 tok/s daily/multimodal), 7B–9B Q4_K_M (~7–11 tok/s private drafts/reasoning), and tiny local embeddings (`nomic-embed-text-v1.5`) for Zotero/PDF RAG.
3. **PhD Research, Reading & Native Realtime Overleaf-Equivalent Writing:**
   - Plain local `.tex`, `.typ`, and `.bib` files synced via Git (`lazygit` / GitHub / Overleaf Git remote) so coding agents can directly edit, lint, and verify manuscripts.
   - **Writing tools:** `Typst + tinymist` (sub-20 ms preview, ~30 MB), curated `texliveMedium` + `tectonic` + `texlab`, `Setzer` (lightweight native GTK TeXstudio replacement with live PDF + SyncTeX), `Zed` + `Zathura` (SyncTeX), `Pandoc`, `Quarto`.
   - **Reading & Knowledge:** `Sioyek` (academic PDF reader with equation/figure Portals), `Zotero` (+ Better BibTeX), `Obsidian`.
   - **Zero-SSD-churn compiles:** `~/.latexmkrc` forces `$emulate_aux = 1` with `$aux_dir = '/tmp/latexmk-aux'` (`tmpfs`), keeping live-preview compiles off the DRAM-less SSD and Git repos clean.
4. **Developer Environment (Python, C/C++, Shell, Data):**
   - Terminal & multiplexer: **Kitty** (`TokyoNight`) + **Zsh + Oh My Zsh + Powerlevel10k** + **Zellij** (`compact`, `session_serialization = false`).
   - Python: `uv` (hardlink mode on Btrfs), `ruff`, `basedpyright`, `duckdb`, `sqlite`, `pre-commit`.
   - C/C++: `gcc`, `clang`, `clang-tools` (`clangd`), `cmake`, `ninja`, `meson`, `gnumake`, `pkg-config`, `gdb`, `lldb`, `valgrind`, `strace`, `ccache` (`CCACHE_DIR=/tmp/ccache`).
   - Git/SSH/Net: `git`, `gh`, `lazygit`, `delta`, `openssh`, `curl`, `wget`, `xh`, `rsync`, `rclone`, `bind`.

## UX & Resource Philosophy
- **Lightweight & frictionless first:** Leave maximum RAM, CPU, and thermal headroom for actual work.
- **Mostly-factory Niri desktop (~350–450 MB RAM):** Scrollable columns solve the 15.6" 1080p cramped-tiling problem cleanly (`Editor 50% | Live PDF 50% | Agent Terminal 50%`) without heavy configuration maintenance or desktop environment bloat.
- **Protect hardware longevity:** Explicitly defend the 256 GB DRAM-less SSD from write amplification and cap APU sustained heat/wattage to protect the 72%-health battery.
