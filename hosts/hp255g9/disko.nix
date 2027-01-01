# Disko declarative partitioning for GIGABYTE GP-GSM2NE3256GNTD (256 GB Phison E13 DRAM-less NVMe)
# Layout: GPT -> 1 GiB EFI System Partition + LUKS2 (TRIM/discard enabled) -> Btrfs (zstd:1, noatime)
# Note: No disk swap partition/swapfile — swap is handled purely by compressed ZRAM in RAM (0 SSD wear).
# Note: Do NOT put 'nodatacow' as a subvolume mountOption on Btrfs (it is filesystem-wide);
#       instead, modules/ssd-defense.nix sets chattr +C (NOCOW) specifically on /var/lib/llama-swap/models.
{
  disko.devices = {
    disk = {
      nvme0 = {
        type = "disk";
        device = "/dev/nvme0n1";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              size = "1G";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };

            luks = {
              size = "100%";
              content = {
                type = "luks";
                name = "cryptroot";
                # Prompt interactively during install (zero passwords stored in Git)
                askPassword = true;
                extraFormatArgs = [
                  "--type" "luks2"
                  "--cipher" "aes-xts-plain64"
                  "--hash" "sha512"
                  "--iter-time" "2000"
                  "--pbkdf" "argon2id"
                ];
                settings = {
                  # Critical for NVMe endurance & SLC cache recovery through LUKS2
                  allowDiscards = true;
                  # Reduces CPU overhead on NVMe queues (safe on modern kernels)
                  bypassWorkqueues = true;
                };
                content = {
                  type = "btrfs";
                  extraArgs = [ "-f" "-L" "nixos" ];
                  subvolumes = {
                    "/@" = {
                      mountpoint = "/";
                      mountOptions = [ "compress=zstd:1" "noatime" "space_cache=v2" "discard=async" ];
                    };
                    "/@home" = {
                      mountpoint = "/home";
                      mountOptions = [ "compress=zstd:1" "noatime" "space_cache=v2" "discard=async" ];
                    };
                    "/@nix" = {
                      mountpoint = "/nix";
                      mountOptions = [ "compress=zstd:1" "noatime" "space_cache=v2" "discard=async" ];
                    };
                    "/@log" = {
                      mountpoint = "/var/log";
                      mountOptions = [ "compress=zstd:1" "noatime" "space_cache=v2" "discard=async" ];
                    };
                    "/@models" = {
                      mountpoint = "/var/lib/llama-swap";
                      mountOptions = [ "compress=zstd:1" "noatime" "space_cache=v2" "discard=async" ];
                    };
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
