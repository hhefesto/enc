# One disk, bootable either way: a 1 MiB BIOS boot partition for GRUB on
# SeaBIOS, a 512 MiB ESP for UEFI, and the rest ext4 (directo's
# plan-terranix infra/hosts/disko.nix).
{ disk }:
{
  disko.devices.disk.main = {
    type = "disk";
    device = disk;
    content = {
      type = "gpt";
      partitions = {
        bios = {
          size = "1M";
          type = "EF02";
        };
        esp = {
          size = "512M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
