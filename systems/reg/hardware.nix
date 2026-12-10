{ modulesPath, ... }: {
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  boot.loader.grub = {
    efiSupport = true;
    efiInstallAsRemovable = true;
    device = "nodev";
    # /boot is a 106M ESP and each kernel+initrd pair is ~42M, while the
    # installer copies the new pair before pruning the old one. Keeping more
    # than the newest generation there runs out of space every other switch.
    configurationLimit = 1;
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/1FC5-9E05";
    fsType = "vfat";
  };
  boot.initrd.availableKernelModules = [
    "ata_piix"
    "uhci_hcd"
    "xen_blkfront"
    "vmw_pvscsi"
  ];
  boot.initrd.kernelModules = [ "nvme" ];
  fileSystems."/" = {
    device = "/dev/sda1";
    fsType = "ext4";
  };
  nixpkgs.hostPlatform = "x86_64-linux";
}
