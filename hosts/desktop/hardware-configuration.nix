# ⚠ PLATZHALTER ⚠
#
# Diese Datei MUSS auf dem Zielrechner ersetzt werden, sonst bootet das System nicht
# richtig (falsche Partitionen/Kernelmodule). Siehe README → Installation.
#
#   Bestehendes NixOS:  sudo nixos-generate-config --show-hardware-config > hosts/desktop/hardware-configuration.nix
#   Neuinstallation:    sudo nixos-generate-config --root /mnt
#                       cp /mnt/etc/nixos/hardware-configuration.nix hosts/desktop/
#
# Die Werte unten entsprechen den Partitions-Labels aus dem NixOS-Handbuch
# ("nixos" + "boot") und existieren nur, damit die Config auswertbar ist.
{ lib, ... }:
{
  warnings = [
    "hosts/desktop/hardware-configuration.nix ist noch der PLATZHALTER – bitte durch die generierte Datei ersetzen (siehe README)."
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
