# Hardware profile measured directly from this HP 255 15.6 inch G9 Notebook PC:
# - CPU: AMD Ryzen 5 5625U (Barcelo / Zen 3, 6C/12T)
# - iGPU: AMD Radeon Vega 7 (Barcelo, PCI 1002:15e7, gfx90c)
# - RAM: 2x8 GB DDR4-3200 Dual-Channel (14.43 GiB OS + 512 MiB UMA VRAM)
# - NVMe: Gigabyte GP-GSM2NE3256GNTD (Phison PS5013-E13 PCIe 3.0 x4, DRAM-less HMB)
# - Wi-Fi: Realtek RTL8822CE (10ec:c822, rtw88_8822ce) + GbE RTL8111/8168 (r8169)
{ config, lib, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usb_storage"
    "usbhid"
    "sd_mod"
    "aesni_intel"
    "amdgpu"
  ];
  boot.initrd.kernelModules = [ "dm-snapshot" "cryptd" "amdgpu" ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  # AMD Zen 3 microcode & complete linux-firmware (amdgpu, rtw88, bluetooth)
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  hardware.enableRedistributableFirmware = true;

  # Ensure /var/log is mounted early if persistent logging is ever toggled on
  fileSystems."/var/log".neededForBoot = true;
}
