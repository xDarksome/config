# Disk layout of the existing install, which started on the x16 laptop
# (created by the NixOS installer, NixOS 22.05) and now runs in pc. Fresh
# installs use ./disko.nix instead (`nixosConfigurations.pc-disko`).
{
  boot.initrd.luks.devices."luks-27edfe15-68e6-46c1-bfed-59afd4a317d2".device = "/dev/disk/by-uuid/27edfe15-68e6-46c1-bfed-59afd4a317d2";

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/726ada07-abaf-4945-942e-d5ad5aeb7d8c";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/3397-CC85";
    fsType = "vfat";
  };

  # The release this disk was first installed with. Keep it: it sets the
  # defaults that existing state (e.g. in /var/lib) was created with.
  system.stateVersion = "22.05";
}
