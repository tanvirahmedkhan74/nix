# Native PhD academic writing, paper reading, reference management & complete Python/C/AI dev stack
{ config, pkgs, lib, ... }:

let
  # Storage-smart curated TeX Live (~1.6 GB compressed vs ~7 GB texliveFull)
  # Covers IEEE, ACM, Springer, BibLaTeX/Biber, TikZ/PGFPlots, algorithms, siunitx & modern PhD papers;
  # Tectonic + Typst complement it for instant zero-bloat builds.
  academicTex = pkgs.texliveMedium.withPackages (ps: with ps; [
    latexmk
    biblatex
    biber
    ieeetran
    acmart
    siunitx
    cleveref
    pgfplots
    multirow
    algorithm2e
    algorithmicx
    csquotes
    todonotes
    caption      # Also provides subcaption.sty
    enumitem
    mathtools
  ]);

  # One-shot post-install helper to install fast-moving CLI coding agents & PDF-to-Markdown tools
  # via uv and npm (kept outside nixos-rebuild so weekly agent updates take 5 seconds & never break builds)
  installAiTools = pkgs.writeShellScriptBin "install-ai-tools" ''
    set -e
    mkdir -p "$HOME/.local/npm-global"
    export NPM_CONFIG_PREFIX="$HOME/.local/npm-global"
    export PATH="$HOME/.local/npm-global/bin:$HOME/.local/bin:$PATH"

    echo "==> Installing Python academic PDF parsers & Aider via uv (managed Python 3.12 + CPU wheels)..."
    ${pkgs.uv}/bin/uv tool install --force --upgrade --python 3.12 --torch-backend=cpu --with pymupdf4llm docling
    ${pkgs.uv}/bin/uv tool install --upgrade --python 3.12 aider-chat
    ${pkgs.uv}/bin/uv cache prune

    echo "==> Installing CLI coding agents via npm (into ~/.local/npm-global)..."
    ${pkgs.nodejs_22}/bin/npm install -g \
      @anthropic-ai/claude-code \
      @openai/codex \
      @google/gemini-cli \
      opencode-ai

    echo ""
    echo "Done! Installed tools are on PATH (~/.local/bin and ~/.local/npm-global/bin)."
    echo "Tip: Run any agent against your local Vulkan HuggingFace server using:"
    echo "  OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=local <agent>"
  '';
in
{
  # Reproducible per-project Nix flake shells (auto-activates when cd'ing into a paper/code repo)
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  environment.systemPackages = with pkgs; [
    # --- Academic Writing (Native Realtime Overleaf Stack) ---
    academicTex
    tectonic     # Auto-fetching Rust TeX engine for exotic journal packages
    typst        # Sub-20ms realtime modern typesetting (~30 MB)
    tinymist     # Typst LSP + live preview server
    texlab       # LaTeX LSP for Zed / Neovim
    setzer       # Ultra-light native GTK TeXstudio replacement (live PDF + SyncTeX)
    pandoc
    quarto

    # --- Academic Reading, References & Knowledge Base ---
    evince       # Native GTK3 document viewer (matches WhiteSur-Dark theme; thumbnails, annotations, forms, print)
    sioyek       # GPU-accelerated research PDF reader (Portals for equations/figures + Vim keys)
    zathura      # ~30 MB SyncTeX live-preview PDF viewer for writing
    # zotero     # Temporarily disabled on NixOS 26.11: depends on EOL firefox-esr-140 (uncached & hits web.archive.org HTTP 429); re-enable after nixpkgs updates Zotero's runtime or install via Flatpak/official tarball
    obsidian     # Local Markdown knowledge vault

    # --- Native Code Editors, Terminal (Kitty) & Multiplexer (Zellij) ---
    zed-editor   # Native Rust GPU code editor with built-in Git & AI agent panel
    neovim       # Configured with LazyVim (seeded from home/nvim/)
    tree-sitter  # CLI required by nvim-treesitter (main branch) & LazyVim
    trash-cli    # Safe Trash deletions for Snacks.explorer
    ghostscript  # PDF rendering for Snacks.image
    imagemagick  # Image/LaTeX/PDF conversion for Snacks.image
    lua5_1       # Lua 5.1 runtime for Neovim/Mason luarocks support
    lua51Packages.luarocks # Satisfies Mason luarocks checkhealth
    lua-language-server    # Lua LSP for Neovim/LazyVim config editing
    stylua       # LazyVim default Lua formatter
    shfmt        # Shell formatter
    kitty        # Fast GPU-accelerated Wayland terminal (with Powerlevel10k support)
    zellij       # Ergonomic terminal multiplexer for parallel coding agents
    tmux         # Lightweight fallback for remote SSH compute nodes
    zsh-powerlevel10k

    # --- Git, SSH, Networking & Cloud Data Sync ---
    git
    git-lfs
    gh
    lazygit      # Fast TUI Git client for code repos & Overleaf Git sync
    delta        # Syntax-highlighted Git diffs
    openssh
    curl
    wget
    xh           # Fast HTTP CLI for testing local llama-swap / REST APIs
    rsync
    rclone       # Sync datasets / backups / Zotero libraries cleanly
    bind         # Provides dig, host, nslookup
    cacert

    # --- Python, Data & Agentic Engineering Essentials ---
    uv           # Ultra-fast hard-linked Python env/tool manager (saves SSD space & writes)
    (python3.withPackages (ps: [ ps.pip ]))
    ruff         # Fast Rust Python linter & formatter (loved by coding agents)
    basedpyright # Fast Python type checker / LSP
    duckdb       # Lightweight analytical SQL CLI for CSV/Parquet research data
    sqlite
    nodejs_22
    pre-commit

    # --- C / C++ Native Toolchain, Build Systems & Debugging ---
    gcc
    clang
    clang-tools  # clangd LSP, clang-format, clang-tidy
    gnumake
    cmake
    ninja
    meson
    pkg-config
    autoconf
    automake
    libtool
    gdb
    lldb
    valgrind
    strace
    binutils
    patchelf
    ccache

    # --- Core Shell, Search, Archive & System Inspection Utilities ---
    ripgrep
    fd
    fzf
    jq
    yq-go
    bat
    eza
    tree
    just
    shellcheck
    gnused
    gawk
    gnutar
    gzip
    xz
    zstd
    unzip
    zip
    _7zz
    file
    which
    lsof
    pciutils
    usbutils
    psmisc
    htop
    installAiTools
  ];
}
