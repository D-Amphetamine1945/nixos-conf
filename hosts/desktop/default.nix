{ hostname, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  # ANPASSEN: Grafikkarte – "amd", "nvidia" oder "intel"
  my.gpu = "amd";

  # Tägliches Backup von ~/Documents (restic), gespiegelt nach MEGA – README → Backup
  my.backup.enable = true;
  # MEGA-Ordner für Dokumente-Backup (documents/) und Log-Archiv (logs/)
  my.mega.folder = "/Backups/${hostname}";

  # Secure Boot – vorher README → Secure Boot lesen (Firmware muss in den Setup Mode)
  my.secureBoot.enable = true;

  # Notabschaltung, wenn bei gesperrtem Bildschirm ein USB-Gerät angesteckt oder abgezogen
  # wird. Bei Fehlalarmen (README → Spuren & Notfall) hier ausschalten:
  # my.usbLockGuard.enable = false;

  # Wert aus der bei der Installation generierten configuration.nix übernehmen
  # und danach NIE wieder ändern (steuert Datenformate, nicht die NixOS-Version).
  system.stateVersion = "26.11";
}
