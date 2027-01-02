---
name: academic-nix-devshells
description: >-
  Manages reproducible academic research and writing environments using Nix
  devShells, direnv/nix-direnv, curated TeX Live (academicTex), Tectonic, Typst
  and tinymist, tmpfs latexmk builds, SyncTeX PDF viewers, Python uv, and C/C++
  toolchains. Use this skill when adding LaTeX packages, updating
  templates/paper/flake.nix, editing modules/academic-dev.nix, or fixing paper
  build errors without bloating the 256 GB SSD.
---

# Academic Writing & Reproducible Nix DevShells

This workstation targets fast, native, Git-friendly PhD manuscripts (`.tex`, `.typ`, `.bib`) with zero SSD write churn and zero Docker Overleaf CE bloat.

## Core Rules

- **NEVER install `texliveFull` (~7 GB) or Docker Overleaf CE (~10–15 GB).** Use `academicTex` (`pkgs.texliveMedium.withPackages`), `tectonic`, or `typst`.
- **Keep LaTeX aux churn in `tmpfs`:** Preserve `~/.latexmkrc` (`$emulate_aux = 1; $aux_dir = '/tmp/latexmk-aux';`) so live-preview compiles (`tex-watch`) stay off the DRAM-less SSD and keep Git repos spotless.
- **Keep Python/C build caches light:** `UV_LINK_MODE = "hardlink"` (Btrfs zero-duplication) and `CCACHE_DIR = "/tmp/ccache"`.
- **Note on Zotero:** Currently commented out in `modules/academic-dev.nix` due to EOL `firefox-esr-140` uncached dependency on NixOS 26.11; re-check nixpkgs before re-enabling.

## Safe Recipes

### 1. Adding a Missing LaTeX Package
- **Single paper only (preferred):** Add the lowercase CTAN package name to `tex` in that paper's local `flake.nix` (copied from `templates/paper/flake.nix`), or compile with `tectonic` (auto-fetches missing packages on demand).
- **System-wide:** Verify the attribute exists first:
  ```bash
  nix search nixpkgs texlivePackages.<pkg>
  ```
  Then add `<pkg>` to `academicTex` in `modules/academic-dev.nix`, verify with `nix eval`, and run `rebuild`.

### 2. Spinning Up a New Paper Repo
```bash
cp -r ~/nix/templates/paper /path/to/new-paper
cd /path/to/new-paper
direnv allow
```
- Uses `nix-direnv` (cached evaluation, instant shell entry).
- Keep `templates/paper/flake.nix` package list aligned with `academicTex` when adding universally useful packages.

### 3. Live Writing Loops & Viewers
- LaTeX: `tex-watch main.tex` (`latexmk -pvc -pdf -view=none`) paired with `zathura main.pdf` or `setzer`.
- Typst: `typ-watch main.typ` (sub-20 ms preview) or Zed + `tinymist` (`exportPdf = "onSave"`).
- Reading PDFs: `sioyek` (equation/figure Portals + Vim keys) or `evince` (default GTK3 viewer matching `WhiteSur-Dark`).
- Git / Overleaf sync: `lg` (`lazygit`) + `git` with `delta`.

### 4. Python & C/C++ Tooling
- Python: `uv`, `ruff`, `basedpyright`, `duckdb`, `sqlite`, `pre-commit`.
- C/C++: `gcc`, `clang`, `clang-tools` (`clangd`), `cmake`, `ninja`, `meson`, `gdb`, `lldb`, `valgrind`, `strace`, `ccache`.

## Verification Checklist

- [ ] New `texlivePackages.*` attribute verified via `nix search` (no typos, no `texliveFull`).
- [ ] `nix eval ~/nix#nixosConfigurations.hp255g9.config.system.build.toplevel.drvPath` succeeds (or `nix flake check` inside the paper repo).
- [ ] Confirm `.latexmkrc` still targets `/tmp/latexmk-aux` and `templates/paper/flake.nix` stays minimal.
