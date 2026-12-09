{ username, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  # ANPASSEN: Grafikkarte – "amd", "nvidia" oder "intel"
  my.gpu = "amd";

  # Tägliches Backup von ~/Documents (restic) – Einrichtung: README → Backup
  my.backup = {
    enable = true;
    # ANPASSEN: externe Platte mit dem Dateisystem-Label "Backup"
    # (PCManFM bzw. udisks hängen sie unter /run/media/<user>/<Label> ein)
    mountPoint = "/run/media/${username}/Backup";
    repository = "/run/media/${username}/Backup/restic";
  };

  # Secure Boot – vorher README → Secure Boot lesen (Firmware muss in den Setup Mode)
  my.secureBoot.enable = true;

  # Notabschaltung, wenn bei gesperrtem Bildschirm ein USB-Gerät angesteckt oder abgezogen
  # wird. Bei Fehlalarmen (README → Spuren & Notfall) hier ausschalten:
  # my.usbLockGuard.enable = false;

  # Wert aus der bei der Installation generierten configuration.nix übernehmen
  # und danach NIE wieder ändern (steuert Datenformate, nicht die NixOS-Version).
  system.stateVersion = "26.11";
}
