# Bare-Metal NixOS System Design for AI Agents, PhD Research & Local LLMs

> [!IMPORTANT]
> **Hardware Audit First:** This blueprint is engineered directly from a live inspection of your actual machine — **HP 255 15.6" G9 Notebook PC** — rather than generic desktop-workstation advice. Your hardware has **three specific physical bottlenecks** (a **256 GB DRAM-less NVMe SSD**, a **15 W thin-chassis APU**, and **16 GB shared UMA RAM with a Vega 7 `gfx90c` iGPU**) that would quickly degrade or bottleneck a naive NixOS or local-LLM install if not engineered around from day one.

---

## 1. Live Hardware & Constraint Audit

| Component | Measured / Detected Hardware | Engineering Implication for AI & PhD Work |
| :--- | :--- | :--- |
| **Chassis / Model** | **HP 255 15.6" G9 Notebook PC** (1080p eDP display) | Entry-business thin laptop with a modest single-fan/heatpipe cooling assembly; sustained 25 W+ loads will spike temps and noise. |
| **CPU** | **AMD Ryzen 5 5625U** (Barcelo / Zen 3, 6C / 12T, 15 W nominal, 4.39 GHz boost, AVX2/FMA3, 16 MB L3) | Strong multi-thread efficiency for LaTeX/Typst, Rust/Python tooling, and agent orchestration. Currently using `amd-pstate-epp` (`powersave` + `balance_performance`). |
| **GPU** | **AMD Radeon Vega 7 iGPU** (`1002:15e7`, Barcelo `gfx90c`, 7 CUs up to 1800 MHz) — **no discrete GPU** | **ROCm is not officially supported on `gfx90c`** (requires fragile `gfx900` overrides). **Vulkan (`RADV` + `llama-cpp-vulkan`)** is the clean, native acceleration path. |
| **RAM & UMA/GTT** | **16 GB Dual-Channel DDR4-3200 (2×8 GB)** — `P0 CHANNEL A` Micron `8ATF1G64HZ-3G2R1` + `P0 CHANNEL B` `D22.2756BS.001` (`14.43 GiB` OS-visible + `512 MiB` BIOS UMA VRAM; default Linux GTT pool = **`7.22 GiB`**) | **Best-case bandwidth for 16 GB:** full dual-channel 3200 MT/s (~51.2 GB/s theoretical, ~35–42 GB/s practical), delivering ~2× the token/s of single-channel. Raising kernel `ttm.pages_limit` unlocks ~10 GiB dynamic GTT without stealing idle RAM. Both slots are occupied, so keeping the desktop lean (~350–450 MB with Niri) maximizes available RAM without buying a 2×16 GB kit. |
| **Storage (Critical)** | **Gigabyte GP-GSM2NE3256GNTD** — **256 GB** (`238.5 GiB`), **Phison PS5013-E13 PCIe 3.0 x4 (DRAM-less, HMB active)**, **300 TBW**; **SMART verified:** **12% used** (`27.46 TB` written / `29.69 TB` read, `11,349` hrs, `100%` spare, `0` media errors, `479` unsafe shutdowns, sensor peak **`56 °C`** vs. `70 °C` warn) | **#1 bottleneck.** Drive health is good right now (88% endurance remaining), *but* DRAM-less + small SLC cache + warm `56 °C` controller means eliminating swapfile, `/tmp`, TeX build churn, and browser cache writes is critical. The 479 unsafe shutdowns also favor crash-safe Btrfs CoW with moderate flush windows (5–10 s). Bonus: drive supports faster native **`4Kn` (`4096 B`, `rp=0x01`)** LBA format on clean wipe. |
| **Wireless / NIC** | **Realtek RTL8822CE** (`rtw88_8822ce`) + RTL8111 GbE | Known Linux PCIe ASPM drop/latency quirks; requires explicit `rtw88_pci disable_aspm=y` modprobe rules + cold boot. |
| **Battery & Idle Temps** | `BAT1` (`PABAS0241231`): **2617 / 3620 mAh (72.3% health)**; Idle temps: CPU `45.4 °C`, iGPU `41.0 °C`, NVMe controller `44.9 °C` | Battery already has ~28% wear. Sustained 85–95 °C heat during plugged-in AI workloads accelerates battery degradation; hard thermal & wattage caps are essential. |
| **Current OS Overhead** | Ubuntu 26.04.1 LTS (LUKS + LVM + **4 GB disk `/swap.img`** + **17 Snap loop mounts**) | Eliminating Snap loop mounts and replacing the disk swapfile with **ZRAM** immediately frees disk space, RAM, and SSD write cycles. |

> [!TIP]
> **Verified Live Checks:** Both hardware checks are complete—your RAM is confirmed **2×8 GB dual-channel DDR4-3200 MT/s**, and your NVMe SMART health is confirmed **12% used (27.46 TB written, 0 media errors, 100% spare, HMB active)**. Optional clean-install step before partitioning from the NixOS live USB: switch the drive from 512 B to its faster native 4Kn LBA format (`sudo nvme format -l 1 /dev/nvme0n1`).

---

## 2. OS Verdict: Is NixOS Really the Best Choice Here?

**Short answer: Yes — NixOS 26.11 ("Zokor", current stable) is an *outstanding* match for your PhD + AI workstation, *provided* you engineer around three NixOS-specific traps on a 256 GB DRAM-less SSD.**

### Why NixOS Wins for Your Exact Use Case
1. **PhD Reproducibility by Design:** Every paper, experiment, Python/R/Julia environment, LaTeX/Typst toolchain, and benchmark script lives in a per-project `flake.nix` + `direnv`. Three years later during journal revisions, `cd paper-2027` recreates the exact compiler, packages, and plot generator bit-for-bit.
2. **One-File Hardware Tuning:** Kernel parameters (`ttm.pages_limit`, `amd_pstate=active`), Realtek Wi-Fi fixes, `zramSwap`, `tmpfs`, `ryzenadj` thermal limits, and `services.llama-swap` are declared in one Git-tracked repo — never lost after an OS reinstall or upgrade.
3. **Atomic Rollbacks & Zero Bloat:** No Snap loop mounts, no stray PPA breakage, and instant boot-menu rollback if a kernel update misbehaves with `amdgpu` or `rtw88`.

### The 3 NixOS Traps You Must Neutralize (and How)

| Trap | Why It Hurts This Laptop | Mandatory Fix in This Blueprint |
| :--- | :--- | :--- |
| **1. Dynamic Binary / Agent Breakage** | Coding agents (`claude-code`, `codex`, `opencode`, Antigravity, VS Code extensions, `uv` Python wheels with C/Rust `.so` libs) expect standard FHS `/lib64/ld-linux-x86-64.so.2`. | Enable **`programs.nix-ld.enable = true`** with core C/C++/OpenGL/zlib/SSL libraries, plus use **`uv`** for Python projects instead of fighting `poetry2nix`. |
| **2. `/nix/store` Bloat & SSD Wear** | Keeping 30 generations + local compilation + full TeX Live (`~7 GB`) eats 60–100 GB and hammers the Phison E13 DRAM-less SSD. | **Btrfs `compress=zstd:1`**, `auto-optimise-store = true` (hard-link dedup), weekly GC (`--delete-older-than 7d`), max 5 boot generations, **never compile big packages from source** (binary cache only), and use **Typst / Tectonic** instead of `texliveFull`. |
| **3. Heavy Local Build Heat** | Default `nix` runs builds across all 12 threads at 100% CPU, spiking the HP 255 G9 to 95 °C. | Cap `nix.settings.cores = 4; max-jobs = 2;` and enforce a hardware SMU thermal ceiling via **`ryzenadj`**. |

### Honest Alternatives Comparison

| Distro | Verdict for Your Hardware & Workflow |
| :--- | :--- |
| **NixOS 26.11 (Recommended)** | Best long-term reproducibility, zero bloat, declarative SSD/thermal/LLM tuning, atomic rollbacks. Higher week-1 learning curve; solved cleanly with the flake blueprint below. |
| **CachyOS (Arch-based, Btrfs + ZRAM)** | Best alternative if you want zero FHS friction for bleeding-edge coding agents + `znver3`-optimized binaries out of the box. Pair with **Nix package manager / Home Manager** for PhD reproducibility. |
| **Fedora Workstation 43/44 + Nix** | Best "just works" mainstream fallback with Btrfs `zstd` + ZRAM enabled by default and rock-solid Wayland/Mesa updates, though less declarative than NixOS. |

---

## 3. System Architecture Overview

```mermaid
flowchart TD
    HW["HP 255 G9 Hardware<br/>Ryzen 5 5625U · Vega 7 gfx90c · 16 GB RAM · 256 GB Phison E13"]

    subgraph L1["Layer 1: Kernel, Storage & Thermal Defense"]
        SSD["Btrfs zstd:1 + noatime + discard=async<br/>ZRAM 75% (Zero Disk Swap) + tmpfs /tmp (4G)"]
        THM["amd_pstate=active + PPD/TLP<br/>ryzenadj SMU Cap (18W STAPM / 82°C Tctl)"]
        GPU["ttm.pages_limit = 10 GiB GTT<br/>Mesa RADV Vulkan + rtw88 ASPM Fix"]
    end

    subgraph L2["Layer 2: Hybrid AI Runtime"]
        LOC["Local Engine: services.llama-swap<br/>llama-cpp-vulkan + direct -hf HuggingFace<br/>Auto-unload TTL 300s (0 idle RAM/heat)"]
        CLD["Cloud Frontier APIs<br/>Heavy multi-file Coding Agents & Deep Synthesis"]
        PY["uv + nix-ld + per-project flake.nix"]
    end

    subgraph L3["Layer 3: Native Desktop & PhD Apps"]
        WM["Lightweight Wayland: KDE Plasma 6 or Niri/Hyprland"]
        CODE["Coding Agents: Claude Code / Codex / OpenCode / Aider<br/>Editors: Zed or Neovim + Ghostty + zellij"]
        WRITE["Native Realtime Overleaf Stack<br/>Typst + Tinymist / Tectonic + Zathura<br/>GUI Collab: Texpile or TeXlyre"]
        RES["Research & Reading<br/>Zotero 7 + Better BibTeX · Sioyek PDF · Obsidian/Markdown<br/>Docling / PyMuPDF4LLM for Agent PDF Parsing"]
    end

    HW --> L1
    L1 --> L2
    L2 --> L3
```

---

## 4. SSD Endurance & Write-Amplification Defense (256 GB Phison E13)

Your Gigabyte GP-GSM2NE3256GNTD is a **DRAM-less PCIe 3.0 x4 NVMe (300 TBW)**. DRAM-less drives rely on Host Memory Buffer (HMB) and a small dynamic SLC write cache that shrinks dramatically once the drive passes **70–75% full**.

### Six Non-Negotiable Storage Rules
1. **Btrfs with `compress=zstd:1,noatime,space_cache=v2,discard=async`:**
   - `zstd:1` compresses `/nix/store`, source repos, LaTeX/Typst sources, Markdown notes, and Python packages by **35–55%** — directly reducing physical NAND writes and stretching 238.5 GiB to feel like ~330 GiB with negligible CPU overhead on Zen 3.
   - Use separate subvolumes: `@` (root), `@nix` (`/nix`), `@home` (`/home`), `@log` (`/var/log`), and mark `@models` (`~/.cache/llama.cpp` / `~/.cache/huggingface`) with **`nodatacow` or `compress=no`** (quantized GGUF weights are incompressible random-looking floats; skipping compression avoids wasted CPU cycles).
2. **Delete Disk Swap → Pure ZRAM Swap (`zstd`, 75% of RAM ≈ 11 GiB):**
   - Replaces Ubuntu's 4 GB `/swap.img`. Cold browser tabs and idle IDE buffers compress ~3:1 in RAM with **0 bytes written to NVMe**.
   - Pair with `vm.swappiness = 180` and `vm.page-cluster = 0` (the Linux kernel recommendation *specifically* for ZRAM-only setups).
3. **`/tmp` on `tmpfs` (capped at 4 GiB) + Volatile `journald`:**
   - Coding agents, compilers (`rustc`, `gcc`), `latexmk` auxiliary files (`.aux`, `.log`, `.fls`, `.fdb_latexmk`), and test runners generate millions of short-lived temp files. Putting `/tmp` in RAM absorbs them completely.
   - Set `journald` to `Storage=volatile` (`RuntimeMaxUse=64M`) — or `Storage=persistent` with `SyncIntervalSec=15m` if you need crash logs across reboots.
4. **Balanced Write Coalescing for DRAM-less NAND (Crash-Safe):**
   - Given the **479 unsafe shutdowns** recorded in SMART, use moderate writeback tuning (`vm.dirty_writeback_centisecs = 1000` (10 s) and `vm.dirty_expire_centisecs = 2000` (20 s)) instead of extreme 30–60 s delays—still batching small bursts from coding agents, SQLite, and Git while minimizing risk on abrupt power loss.
   - *Tip:* Enable `profile-sync-daemon` (`services.psd.enable = true`) to move your browser profile (Firefox/Zen/Chromium SQLite/cache churn) into `tmpfs` and sync cleanly to disk hourly/on shutdown — this alone cuts desktop SSD writes by **30–50%**!
   - *TeX/Typst bonus:* Configure `latexmk` (`$out_dir = '/tmp/tex-build';`) so continuous live-preview rebuilds write all `.aux`/`.log`/`.fls` churn to `tmpfs` (**0 SSD writes** + spotless Git repos).
5. **Strict Nix Store Discipline:**
   - `nix.settings.auto-optimise-store = true` deduplicates identical files across generations via hard links.
   - Weekly `nix.gc` (`--delete-older-than 7d`) + `boot.loader.systemd-boot.configurationLimit = 5`.
   - Avoid `dockerd` overlayfs bloat; if you ever need containers, use rootless **Podman** with periodic `podman system prune` and keep **no heavy self-hosted Overleaf Docker stack** on this 256 GB drive.
6. **Keep ≥ 50–60 GiB Free (25% Headroom) for SLC Cache & Wear Leveling:**

### Realistic 238.5 GiB Disk Budget
| Partition / Workload | Target Budget | Notes |
| :--- | :---: | :--- |
| NixOS system + `/nix/store` (compressed `zstd:1`) | 25–35 GiB | 5 generations max, binary cache only |
| Academic stack (Typst, Tectonic/minimal TeX, Zotero, PDFs) | 15–25 GiB | Avoid `texliveFull` (~7 GB uncompressed) |
| Active coding repos, `uv` cache, agent tooling | 25–35 GiB | Clean `node_modules` / `target/` regularly |
| Local HuggingFace GGUF models (3–5 curated quants) | 25–35 GiB | Keep ~3–4 active models; delete unused ones |
| Personal files & research datasets | 30–40 GiB | Offload bulk raw datasets to external/cloud |
| **Protected Free Headroom (SLC Cache + Wear Leveling)** | **≥ 60 GiB** | **Never fill past 75% on a DRAM-less drive** |

---

## 5. CPU, iGPU & Thermal Engineering (Ryzen 5 5625U)

> [!WARNING]
> **Do NOT enable `services.thermald` on this machine.** `thermald` is Intel-only and does nothing on AMD Ryzen APUs.

Your Ryzen 5 5625U is already running `amd-pstate-epp` (`powersave` governor + `balance_performance` EPP). On NixOS, layer **three clean mechanisms**:

1. **Firmware Frequency Scaling (`amd_pstate=active`) + Power Profile Manager:**
   - Use **`services.power-profiles-daemon.enable = true`** (integrates seamlessly with KDE/GNOME/Waybar quick toggles) **OR** **`services.tlp.enable = true`** (never both — they conflict!).
   - On AC during normal research/coding: `balance_performance`. During long overnight/unattended agent runs or on battery: `power` / `balance_power`.
2. **Hard Physical Wattage & Temperature Clamp via `ryzenadj`:**
   - `amd-pstate-epp` only sends *hints*; a heavy compile loop or local Vulkan LLM inference will still push the 5625U to ~25 W and 90–95 °C, heating the adjacent battery (already at 72.3% health).
   - A lightweight `systemd` timer (every 60 s + on resume, because laptop ECs can reset SMU values on AC events/suspend) running `ryzenadj` enforces a rock-solid physical cap:
     - **Daily AI / Dev Profile (Cool & Fast):** `--stapm-limit=18000 --fast-limit=22000 --slow-limit=20000 --tctl-temp=82`
     - **Silent Reading / Writing Profile:** `--stapm-limit=12000 --fast-limit=15000 --slow-limit=15000 --tctl-temp=75`
3. **Realtek RTL8822CE Stability & Live Thermal Observability:**
   - Add `options rtw88_pci disable_aspm=y disable_msi=y` and `options rtw88_core disable_lps_deep=y`, plus `networking.networkmanager.wifi.powersave = false`. (Requires a **cold power-off** after first apply!)
   - **Monitoring toolkit:** `btop` (CPU/RAM/disk I/O), `amdgpu_top` (live Vega 7 VRAM/GTT/clock/temp — essential when tuning local LLMs!), `lm_sensors` (`k10temp` + `nvme` + `hp-wmi` fan RPM), `nvme-cli` (monthly TBW check), and `iotop-c` (catch any rogue coding agent thrashing disk).
   - **HP BIOS check:** Enter HP BIOS (`F10`) and enable **Adaptive Battery Optimizer** / battery care (if available on your G9 firmware revision) to protect the Li-ion pack while plugged in.

---

## 6. Local HuggingFace Models on Vega 7 (`gfx90c`) + 16 GB RAM

### Why `llama-cpp-vulkan` + `services.llama-swap` Beats Everything Else Here
1. **Vulkan (`RADV`) > ROCm on `gfx90c`:** ROCm does not officially support Barcelo Vega 7 (`gfx90c`) and needs brittle `HSA_OVERRIDE_GFX_VERSION=9.0.0` hacks. `pkgs.llama-cpp-vulkan` works natively over Mesa RADV with zero SDK bloat (~50 MB vs. multi-GB ROCm libraries — huge on a 256 GB SSD!).
2. **Unlocking GTT Memory (`ttm.pages_limit`):**
   - Right now, your kernel caps GTT at **`7.22 GiB`** (50% of 14.43 GiB visible RAM).
   - Adding `ttm.pages_limit=2621440 ttm.page_pool_size=2621440` raises the dynamic GTT ceiling to **10 GiB** (`10 × 1024 × 1024 / 4 = 2,621,440` 4 KB pages).
   - Because GTT is allocated *dynamically*, when no model is loaded, your OS still has all 14.4 GiB free. (Keep BIOS UMA Frame Buffer at **512 MB** — already optimal on your machine!)
3. **One-Command HuggingFace Loading + Zero Idle Footprint (`llama-swap`):**
   - `llama-server` supports **`-hf <org>/<repo>:<quant>`** natively — pulling and caching any HuggingFace GGUF directly with zero manual conversion or Modelfiles.
   - Putting NixOS's native **`services.llama-swap`** in front gives every app (Neovim, Zed, OpenCode, Aider, Open WebUI, Zotero/Obsidian plugins) a **single local OpenAI-compatible endpoint (`http://127.0.0.1:8080/v1`)** that:
     - Loads whichever HuggingFace model you request on demand,
     - Swaps models cleanly so two models never collide in 16 GB RAM,
     - **Auto-unloads after `ttl = 300` (5 minutes idle)** → **0 GB RAM used, 0 W iGPU draw, cool laptop!**
   - *(Optional alternative)*: If you prefer **Ollama**, Ollama's Vulkan backend works on AMD iGPUs too, but you **must** set both `OLLAMA_VULKAN=1` and `OLLAMA_IGPU_ENABLE=1` (Ollama skips iGPUs by default). Still, `llama-swap` + `llama-cpp-vulkan` uses less disk space, gets day-0 HuggingFace GGUF architecture support, and exposes `-fa on -ctk q8_0 -ctv q8_0` cleanly.

### Honest Performance & Model Sizing for 16 GB DDR4 + Vega 7

> [!NOTE]
> Token generation speed on an APU is **DDR4 memory-bandwidth bound**: dual-channel DDR4-3200 delivers ~35–42 GB/s practical (~2× faster than single-channel ~18–22 GB/s). Always pass **`--flash-attn on --cache-type-k q8_0 --cache-type-v q8_0`** to shrink KV-cache RAM by ~50%.

| Tier | Model Size & Quant | RAM + KV Footprint | Expected Speed (Dual-Ch DDR4) | Best Use Case on This Machine |
| :--- | :--- | :---: | :---: | :--- |
| **Tier 1: Always-Snappy** | **1.5B–4B dense (`Q4_K_M`)** e.g., `Qwen3-4B`, `Gemma-3-4B` (multimodal!), `Qwen2.5-Coder-3B` | ~2.5–3.5 GB | ~15–28 tok/s | Inline FIM autocomplete, quick paper/figure Q&A, LaTeX/Typst phrasing fixes, offline travel writing |
| **Tier 2: Deep Local Work** | **7B–9B dense (`Q4_K_M` / `IQ4_XS`)** e.g., `Qwen3-8B` (thinking mode), `Qwen2.5-Coder-7B` | ~5.5–7.5 GB (with 16k–32k ctx) | ~6–11 tok/s | Private unpublished PhD drafts, structured paper synthesis, local reasoning, small-repo edits |
| **Tier 3: Local Embeddings & Utilities** | **100M–600M** e.g., `nomic-embed-text`, `bge-m3`, `qwen3-embedding-0.6b`, `faster-whisper-small` | < 1.2 GB | Very fast | Local RAG over your Zotero PDF library, semantic search, lecture/meeting transcription |
| **Avoid Locally (Use Cloud)** | **14B–32B+ dense / Heavy autonomous coding loops** | > 10–18 GB | < 3 tok/s or swap thrashing | Delegate multi-file agent refactors & 100k+ context literature synthesis to frontier cloud APIs (zero local heat!) |

---

## 7. Complete Native Application Stack (By Use Case)

### A. Desktop Environment & Terminal (Low RAM, Crisp 1080p Typography)
- **Option 1 (Keyboard-Driven / Lowest Overhead, ~350–500 MB RAM): Niri** (scrollable tiling Wayland compositor — *phenomenal* on a 15.6" 1080p screen because you can scroll horizontally between Editor, Live PDF, PDF Reader, and Coding Agent terminals without squishing windows!) or **Hyprland / Sway** + `waybar` + `fuzzel`.
- **Option 2 (Zero-Tinkering Polish, ~700–900 MB RAM): KDE Plasma 6 (Wayland)** — native fractional scaling, Okular/power slider integration, rock-solid multi-monitor HDMI output for lectures/presentations.
- **Terminal & Multiplexer:** **Ghostty** or **Foot** (ultra-light native Wayland GPU/CPU terminals) + **`zellij`** or **`tmux`** (run parallel coding agents cleanly without opening 6 Electron windows).

### B. Coding Agents & Engineering Stack
- **CLI Coding Agents (Lowest RAM/Thermal Footprint):** **Claude Code**, **OpenAI Codex CLI**, **OpenCode** (connects cleanly to *both* cloud APIs and your local `llama-swap` endpoint!), **Aider** (great Git-native workflow for code *and* LaTeX/Typst papers), and **Gemini CLI**.
- **Native Code Editor:** **Zed** (native Rust + GPU-accelerated, < 200 MB RAM, built-in agent panel + local OpenAI-compatible provider support, remote SSH) and/or **Neovim** (zero RAM, VimTeX + Tinymist). Avoid running 3 Electron IDEs simultaneously on 16 GB RAM.
- **Environments & Sandboxing:** **`uv`** (10–100× faster Python envs, single hard-linked cache — saves massive SSD space & writes!), **`direnv` + `nix-direnv`** (auto-loads per-project `flake.nix`), **`git worktree`** (isolate parallel coding agent branches cleanly), **`bwrap` / rootless Podman** for untrusted agent execution.

### C. Native Realtime Overleaf Clones & Academic Writing
For PhD writing combined with coding agents, **local plain-text files + instant native preview** is vastly superior to browser-only Overleaf because your coding agents can edit `.typ`/`.tex`/`.bib` directly, run spell/citation/compile checks, and commit to Git.

| Workflow Need | Best Native Choice | Why It Fits Your Hardware & Agents |
| :--- | :--- | :--- |
| **1. Fastest Native Overleaf Replacement (Modern PhD Papers, Thesis, Slides)** | **Typst + `tinymist`** (inside Zed, Neovim, or VSCodium) | Sub-20 ms realtime live preview, native bibliography/CSL support, **~30 MB total install** (vs. 7 GB TeX Live), tiny CPU spikes, trivial for LLMs/agents to write & fix cleanly. |
| **2. Mandatory Journal LaTeX Submissions (IEEE, Springer, Nature, ACM)** | **`tectonic`** (on-demand package fetcher) *or* minimal **`texlive.combine`** + **`texlab`** + **`zathura`** (SyncTeX bidirectional jump) | Compiles standard `.tex` with live auto-rebuild on save (`latexmk -pvc` or `tectonic -X watch`), tiny RAM (~30 MB for Zathura), and lets coding agents edit/verify `.tex` natively. |
| **3. True Native GUI Overleaf Clone (Split Pane + Realtime Co-Authoring)** | **Texpile** (native offline-first desktop app for LaTeX + Typst + Markdown with live preview & collab) or **TeXlyre** (local-first Yjs P2P Overleaf clone for LaTeX & Typst) | Gives the exact Overleaf split-pane + collaborative experience *without* needing Overleaf CE's Docker + MongoDB + Redis + 7 GB TeX Live stack. Classic GUI fallback: **TeXstudio** or **Setzer**. |
| **4. Reproducible Data-Driven Papers** | **Quarto** + **Pandoc** | Embed Python/R figures directly into LaTeX/Typst/HTML manuscripts; regenerates tables & plots reproducibly. |

> [!CAUTION]
> **Skip self-hosted Overleaf Community Edition (Docker)** on this laptop. Running Overleaf CE + MongoDB + Redis + `texlive-full` inside Docker eats **10–15 GB of disk**, **2–4 GB of idle RAM**, and heavy random SSD I/O on your Phison E13. Use **Typst/Tectonic + Git** or **Texpile/TeXlyre** instead (and sync with co-authors on cloud Overleaf via Overleaf Git bridge when required).

### D. PhD Literature Reading, PDF Parsing & Knowledge Base
- **Reference Manager:** **Zotero 7/8** (native Linux) + **Better BibTeX** (auto-exports live `.bib` files directly into your paper folders) + Zotero local SQLite/MCP integration for agents.
- **Academic PDF Reader:** **Sioyek** — purpose-built for research papers! Features **Portals** (pin an equation, table, or figure on a second window/split while reading pages later), instant reference/figure preview on hover, keyboard-driven highlighting, and tiny GPU/RAM footprint. Pair with **Zathura** for ultra-fast SyncTeX manuscript previews.
- **Notes & Synthesis:** **Obsidian** (lightweight vault of pure local Markdown — great for Zotero integration & graph/backlinks) or **Neovim + `zk` / `marksman`** if you want 0 Electron overhead.
- **PDF → Agent-Ready Markdown/LaTeX Pipeline:** **Docling** (`docling`) or **`pymupdf4llm`** (installed via `uv tool install`) to convert dense two-column academic PDFs with equations and tables into crisp Markdown for your local or cloud LLM agents without wasting tokens.
- **Diagrams & Figures:** **Typst CeTZ / Fletcher**, **Matplotlib / Polars / DuckDB** (via `uv`), **Inkscape** (native vector polishing for publication figures).

---

## 8. Starter Declarative NixOS 26.11 Blueprint

Below is a clean, hardware-tailored core module (`hardware-ai-tuning.nix`) you can drop straight into a NixOS 26.11 flake alongside your `hardware-configuration.nix`:

```nix
{ config, pkgs, lib, ... }:

let
  llamaServer = "${pkgs.llama-cpp-vulkan}/bin/llama-server";
in
{
  # ---------------------------------------------------------------------------
  # 1. KERNEL, GPU (Vega 7 gfx90c) & REALTEK RTL8822CE FIXES
  # ---------------------------------------------------------------------------
  boot.kernelPackages = pkgs.linuxPackages_latest; # Best amdgpu + amd-pstate support

  boot.kernelParams = [
    "amd_pstate=active"
    # Unlock 10 GiB dynamic GTT pool on 16 GB RAM (10 * 1024 * 1024 / 4 = 2621440 pages)
    # Keeps BIOS UMA at 512 MiB so idle RAM stays free for Linux/apps
    "ttm.pages_limit=2621440"
    "ttm.page_pool_size=2621440"
  ];

  # Realtek RTL8822CE stability (requires full power-off cold boot after first switch)
  boot.extraModprobeConfig = ''
    options rtw88_pci disable_aspm=y disable_msi=y
    options rtw88_core disable_lps_deep=y
  '';
  networking.networkmanager.wifi.powersave = false;

  hardware.graphics = {
    enable = true;
    enable32Bit = true; # Mesa RADV Vulkan
  };

  # ---------------------------------------------------------------------------
  # 2. SSD WEAR DEFENSE (256 GB Phison E13 DRAM-less, 300 TBW)
  # ---------------------------------------------------------------------------
  # Replace disk swapfile completely with compressed ZRAM
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 75;
  };

  # Absorb ephemeral compiler / LaTeX / agent temp churn in RAM
  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "4G";
  };

  # Keep systemd journal in RAM (change to persistent + SyncIntervalSec=15m if crash logs needed)
  services.journald.extraConfig = ''
    Storage=volatile
    RuntimeMaxUse=64M
  '';

  # Move browser profile SQLite/cache churn to tmpfs with safe periodic disk sync
  services.psd = {
    enable = true;
    resyncTimer = "1h";
  };

  # ZRAM-optimal VM tuning + write coalescing for DRAM-less NVMe
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.dirty_writeback_centisecs" = 1000; # 10s balanced write coalescing (safe for laptop power events)
    "vm.dirty_expire_centisecs" = 2000;
  };

  # Slim /nix/store & capped thermal load during rebuilds
  boot.loader.systemd-boot.configurationLimit = 5;
  nix = {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      auto-optimise-store = true;
      cores = 4;    # Prevent 12-thread thermal spike on local builds
      max-jobs = 2;
      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };
  };

  # ---------------------------------------------------------------------------
  # 3. THERMAL & POWER CEILING (Ryzen 5 5625U HP 255 G9)
  # ---------------------------------------------------------------------------
  services.power-profiles-daemon.enable = true; # Do NOT enable TLP simultaneously

  # Enforce hard 18W sustained / 82°C Tctl ceiling (re-applied periodically & on resume)
  systemd.services.ryzenadj-limits = {
    description = "Enforce Ryzen 5 5625U cool thermal & wattage ceiling";
    wantedBy = [ "multi-user.target" "post-resume.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=18000 --fast-limit=22000 --slow-limit=20000 --tctl-temp=82";
    };
  };
  systemd.timers.ryzenadj-limits = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "30s";
      OnUnitActiveSec = "2min"; # Re-assert if HP EC resets SMU limits
    };
  };

  # ---------------------------------------------------------------------------
  # 4. COMPATIBILITY FOR CODING AGENTS & PYTHON WHEELS
  # ---------------------------------------------------------------------------
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib zlib zstd openssl curl expat glib nss nspr
      libGL vulkan-loader libxkbcommon wayland
    ];
  };
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # ---------------------------------------------------------------------------
  # 5. LOCAL HUGGINGFACE LLM SERVER (Vulkan + Auto-Unload Proxy)
  # ---------------------------------------------------------------------------
  services.llama-swap = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 8080;
    openFirewall = false;
    settings = {
      globalTTL = 300; # Auto-unload after 5 min idle -> 0 RAM, 0 GPU heat
      models = {
        # Fast everyday / FIM / quick academic edits (~2.8 GB)
        "qwen3-4b" = {
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf unsloth/Qwen3-4B-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };
        # Multimodal text + chart/figure reader (~3.0 GB)
        "gemma3-4b" = {
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf ggml-org/gemma-3-4b-it-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };
        # Deeper local reasoning / private PhD drafts (~5.5 GB)
        "qwen3-8b" = {
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf unsloth/Qwen3-8B-GGUF:Q4_K_M \
              -ngl 99 --ctx-size 16384 -fa on -ctk q8_0 -ctv q8_0 --jinja
          '';
        };
        # Local embeddings for Zotero / RAG (< 600 MB)
        "embed" = {
          cmd = ''
            ${llamaServer} --host 127.0.0.1 --port ''${PORT} \
              -hf nomic-ai/nomic-embed-text-v1.5-GGUF:Q8_0 \
              --embeddings -ngl 99
          '';
        };
      };
    };
  };

  # Ensure user & llama-swap can access /dev/dri/renderD128
  users.groups.render = {};

  # ---------------------------------------------------------------------------
  # 6. CORE NATIVE SYSTEM PACKAGES
  # ---------------------------------------------------------------------------
  environment.systemPackages = with pkgs; [
    # Hardware & Thermal Monitoring
    btop amdgpu_top lm_sensors nvme-cli ryzenadj iotop-c vulkan-tools

    # Dev, Agents & Python
    git gh ripgrep fd fzf jq zellij ghostty zed-editor neovim uv nodejs_22

    # Native Realtime Academic Writing & PDF Research
    typst tinymist tectonic texlab pandoc quarto
    zathura sioyek zotero obsidian
    llama-cpp-vulkan
  ];
}
```

> [!NOTE]
> Remember to add your normal user (and the `llama-swap` service user if customized) to `extraGroups = [ "wheel" "networkmanager" "video" "render" ]` and set `fileSystems."/".options = [ "subvol=@" "compress=zstd:1" "noatime" "discard=async" ];` in your generated `hardware-configuration.nix` (with matching mount options for `@nix`, `@home`, and `nodatacow` for your local GGUF cache subvolume).

---

## 9. High-ROI Hardware Upgrade Path (Optional, When Budget Allows)

Because the **HP 255 G9** has **2 user-accessible DDR4-3200 SO-DIMM slots** and an **M.2 2280 Gen 3 x4 slot**, two inexpensive upgrades completely transform this laptop for AI/PhD work:

1. **SSD Upgrade (Clear #1 Priority):** Swap the 256 GB DRAM-less Gigabyte drive for a **1 TB DRAM-cached PCIe 3.0/4.0 TLC NVMe** (e.g., **SK hynix Gold P31** — famous for ultra-low laptop heat and 750 TBW — or **Samsung 970 EVO Plus / WD Black SN850X**). This eliminates storage stress, runs cooler, and lets you keep `texliveFull` + 10+ local models + Nix generations freely.
2. **RAM Upgrade Later (Lower Priority Now):** Because you already have **2×8 GB dual-channel DDR4-3200**, you are already getting full memory bandwidth for local Vulkan LLMs. Upgrading to **32 GB** requires replacing both sticks with a **2×16 GB DDR4-3200 SO-DIMM kit**—only worth doing later if you decide to run 14B–20B local models (`ttm.pages_limit` raised to 20–24 GiB) alongside heavy browser/IDE sessions.
