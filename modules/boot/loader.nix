# Bootloader: systemd-boot. Mit Secure Boot ersetzt lanzaboote den Installer
# (secureboot.nix), das Bootmenü bleibt systemd-boot.
{ pkgs, ... }:
{
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 10;
    };
    efi.canTouchEfiVariables = true;
    # Bootmenü nur 1 s statt 5 s. Ältere Generation wählen: beim Start eine Pfeiltaste
    # drücken, dann bleibt das Menü stehen.
    timeout = 1;
  };
  # Neuester Kernel (gut für AMD/Gaming, bei NVIDIA eher beim Standard bleiben):
  # boot.kernelPackages = pkgs.linuxPackages_latest;
}
