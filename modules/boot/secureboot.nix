# Secure Boot mit lanzaboote: Die Firmware startet nur noch einen von DIR signierten
# Bootloader und Kernel. Ohne Secure Boot könnte jemand mit kurzem Zugriff auf den Rechner
# Bootloader oder initrd auf der (unverschlüsselten) Boot-Partition austauschen und dein
# LUKS-Passwort beim nächsten Start mitlesen ("Evil Maid").
#
# Schlüssel werden beim ersten Start automatisch erzeugt (/var/lib/sbctl) und beim
# Neustart von systemd-boot in die Firmware eingetragen – dafür muss die Firmware im
# "Setup Mode" sein. Einrichtung Schritt für Schritt: README → Secure Boot
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.secureBoot;
in
{
  options.my.secureBoot.enable = lib.mkEnableOption "Secure Boot mit lanzaboote";

  config = lib.mkIf cfg.enable {
    # lanzaboote ersetzt den systemd-boot-Installer (das Bootmenü bleibt systemd-boot)
    boot.loader.systemd-boot.enable = lib.mkForce false;

    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      autoGenerateKeys.enable = true;
      # Eigene Schlüssel + die von Microsoft (Standard). Ohne die Microsoft-Schlüssel
      # starten manche Grafikkarten/Mainboards nicht mehr (signierte Firmware-Treiber).
      autoEnrollKeys.enable = true;
    };

    # sbctl status / sbctl verify: Stand prüfen
    environment.systemPackages = [ pkgs.sbctl ];
  };
}
