# Virtualisierung: QEMU/KVM + libvirt + virt-manager
{ pkgs, username, ... }:
{
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      swtpm.enable = true; # TPM 2.0 (z. B. für Windows-11-VMs)
    };
  };
  virtualisation.spiceUSBRedirection.enable = true; # USB-Geräte an VMs durchreichen
  programs.virt-manager.enable = true;

  # Bewusst akzeptiert: Die Gruppe "libvirtd" ist faktisch root (VMs können
  # Host-Dateien/-Geräte einbinden). Ohne sie: virt-manager mit qemu:///session.
  users.users.${username}.extraGroups = [
    "libvirtd"
    "kvm"
  ];

  # qemu-system-* für alle Architekturen, qemu-img usw.
  environment.systemPackages = [ pkgs.qemu ];
}
