# Hardware tuning specifically engineered for:
# - HP 255 15.6" G9 (Ryzen 5 5625U Barcelo, 15W chassis, 72.3% health battery)
# - AMD Radeon Vega 7 iGPU (gfx90c, 512 MiB BIOS UMA, 16 GB Dual-Channel DDR4-3200)
# - Realtek RTL8822CE Wi-Fi (rtw88_8822ce)
{ config, pkgs, lib, ... }:

let
  powerCool = pkgs.writeShellScriptBin "power-cool" ''
    echo "Applying SILENT / COOL profile (12W STAPM, 15W boost, 75C Tctl cap)..."
    sudo ${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=12000 --fast-limit=15000 --slow-limit=15000 --tctl-temp=75
    ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set power-saver
  '';

  powerWork = pkgs.writeShellScriptBin "power-work" ''
    echo "Applying DAILY AI / DEV profile (18W STAPM, 22W boost, 82C Tctl cap)..."
    sudo ${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=18000 --fast-limit=22000 --slow-limit=20000 --tctl-temp=82
    ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced
  '';

  powerBoost = pkgs.writeShellScriptBin "power-boost" ''
    echo "Applying BURST COMPILE / LLM profile (25W STAPM, 28W boost, 88C Tctl cap)..."
    sudo ${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=25000 --fast-limit=28000 --slow-limit=25000 --tctl-temp=88
    ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set performance
  '';

  sysHealth = pkgs.writeShellScriptBin "sys-health" ''
    echo "=== HP 255 G9 System Health (CPU / iGPU / NVMe / RAM / LLM) ==="
    echo ""
    echo "-- Temperatures & Fan --"
    ${pkgs.lm_sensors}/bin/sensors 2>/dev/null | grep -E "Tctl|edge|Composite|Sensor|fan|Adapter" || true
    echo ""
    echo "-- Memory & ZRAM --"
    free -h
    ${pkgs.util-linux}/bin/zramctl 2>/dev/null || true
    echo ""
    echo "-- Vega 7 VRAM / GTT Pool --"
    vram_total=$(cat /sys/class/drm/card*/device/mem_info_vram_total 2>/dev/null | head -n1)
    vram_used=$(cat /sys/class/drm/card*/device/mem_info_vram_used 2>/dev/null | head -n1)
    gtt_total=$(cat /sys/class/drm/card*/device/mem_info_gtt_total 2>/dev/null | head -n1)
    gtt_used=$(cat /sys/class/drm/card*/device/mem_info_gtt_used 2>/dev/null | head -n1)
    if [ -n "$gtt_total" ]; then
      printf "VRAM: %d MiB / %d MiB  |  GTT: %d MiB / %d MiB\n" \
        "$((vram_used / 1048576))" "$((vram_total / 1048576))" \
        "$((gtt_used / 1048576))" "$((gtt_total / 1048576))"
    fi
    echo ""
    echo "-- Power Profile & CPU Scaling --"
    echo "Profile: $(${pkgs.power-profiles-daemon}/bin/powerprofilesctl get 2>/dev/null || echo unknown)"
    echo "Driver:  $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver 2>/dev/null) / $(cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference 2>/dev/null)"
    echo ""
    echo "-- Storage & Local LLM Proxy --"
    df -h / /home /nix /tmp /var/lib/llama-swap 2>/dev/null | uniq
    echo "llama-swap: $(systemctl is-active llama-swap 2>/dev/null || echo inactive)  |  earlyoom: $(systemctl is-active earlyoom 2>/dev/null || echo inactive)"
    echo "Loaded model: $(${pkgs.curl}/bin/curl -sf --max-time 1 http://127.0.0.1:8080/running 2>/dev/null || echo unreachable)"
  '';
in
{
  # Use NixOS 26.11 default kernel (modern 6.18+/7.x, 100% binary-cached, rock-solid amdgpu + rtw88)
  boot.kernelPackages = pkgs.linuxPackages;

  boot.kernelParams = [
    # Native AMD Zen 3 CPPC active scaling
    "amd_pstate=active"
    # Unlock 10 GiB dynamic GTT pool for Vega 7 Vulkan LLM inference on 16 GB RAM
    # Formula: 10 GiB * 1024 * 1024 / 4 KiB = 2621440 pages (allocated dynamically only when needed)
    "ttm.pages_limit=2621440"
    "ttm.page_pool_size=2621440"
    # Auto-reset a hung Vega 7 Vulkan compute ring instead of hard-freezing the desktop
    "amdgpu.gpu_recovery=1"
    # Quiet clean boot
    "quiet"
  ];

  # Realtek RTL8822CE stability fix (requires a full power-off cold boot after initial install)
  boot.extraModprobeConfig = ''
    options rtw88_pci disable_aspm=y disable_msi=y
    options rtw88_core disable_lps_deep=y
  '';

  # Mesa RADV Vulkan + VA-API hardware decode for Radeon Vega 7 (gfx90c)
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  # Power & battery management (NEVER enable TLP alongside power-profiles-daemon)
  # Note: Do NOT enable services.thermald (Intel-only).
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # Hard physical SMU power & temperature cap via ryzenadj
  # Prevents 90-95C spikes during agentic builds or local LLM inference and protects the Li-ion battery
  systemd.services.ryzenadj-limits = {
    description = "Enforce Ryzen 5 5625U cool wattage and temperature ceiling (18W / 82C)";
    wantedBy = [ "multi-user.target" "post-resume.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=18000 --fast-limit=22000 --slow-limit=20000 --tctl-temp=82";
    };
  };

  systemd.timers.ryzenadj-limits = {
    description = "Re-assert Ryzen 5 5625U SMU limits in case HP EC resets them on AC/power events";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "30s";
      OnUnitActiveSec = "3min";
      Unit = "ryzenadj-limits.service";
    };
  };

  environment.systemPackages = with pkgs; [
    ryzenadj
    lm_sensors
    amdgpu_top
    btop
    nvme-cli
    iotop-c
    vulkan-tools
    btrfs-progs
    powerCool
    powerWork
    powerBoost
    sysHealth
  ];
}
