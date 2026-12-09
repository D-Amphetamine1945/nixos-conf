{ hostname, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./features.nix # optionale Programme – ändern mit `bash scripts/install.sh`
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

  # Grafische Passwortabfrage beim Booten (README → Passwortabfrage beim Booten). Zurück zur
  # Textabfrage:
  # my.bootSplash.enable = false;

  # Notabschaltung, wenn bei gesperrtem Bildschirm ein USB-Gerät angesteckt oder abgezogen
  # wird. Bei Fehlalarmen (README → Spuren & Notfall) hier ausschalten:
  # my.usbLockGuard.enable = false;

  # Notabschaltung nach 5 falschen Passwörtern bei gesperrtem Bildschirm
  # (README → Sperrbildschirm-Wächter). Anzahl ändern oder ausschalten:
  # my.lockscreenGuard.maxAttempts = 5;
  # my.lockscreenGuard.enable = false;
  # Duress-Passwort: erst den Hash in secrets.yaml unter duress/password eintragen, dann:
  # my.lockscreenGuard.duress = true;
  # Zusätzlich LUKS-Nuke: Das Duress-Passwort löscht vorher alle LUKS-Schlüsselplätze, die
  # Platte ist danach für immer unlesbar (README → Sperrbildschirm-Wächter, erst lesen!):
  # my.lockscreenGuard.nuke = true;

  # Kamera und Mikrofon (Kontrollzentrum, README → Kamera & Mikrofon). Kamera nach dem Start
  # nicht sperren, Mikrofon nach dem Anmelden stumm, ganz ausschalten:
  # my.cameraMic.cameraOffAtBoot = false;
  # my.cameraMic.micOffAtLogin = true;
  # my.cameraMic.enable = false;

  # Erinnerung an Updates beim Anmelden, wenn der Paketstand älter als 14 Tage ist
  # (0 = nie): my.updateReminder.days = 14;

  # Vesktop und AyuGram laufen in einer Sandbox (README → Sandbox). Sie sehen vom Home nur
  # ~/Downloads und vom Netz nur das Internet; weitere Ordner, Webcam für Videoanrufe,
  # Vencord wieder selbst aktualisierend, Netz des Rechners (zur Fehlersuche):
  # my.sandbox.folders = [ "Downloads" "Pictures/Screenshots" ];
  # my.sandbox.camera = true;
  # my.vesktop.systemVencord = false;
  # my.sandbox.network = "host";

  # RAM-Verschlüsselung (AMD SME, README-Security.md → Kaltstart). Bleibt der Bildschirm
  # nach dem Start schwarz: im Bootmenü die vorherige Generation wählen, dann:
  # my.memoryEncryption.enable = false;

  # DMA-Schutz über die IOMMU (README-Security.md → DMA). Zusätzlich schon beim Booten
  # sperren (startet auf manchen Mainboards nicht), bzw. ganz aus:
  # my.dmaProtection.earlyBoot = true;
  # my.dmaProtection.enable = false;

  # Setzt scripts/hardware-config.sh aus der configuration.nix des Installers.
  # Danach NIE wieder ändern (steuert Datenformate, nicht die NixOS-Version).
  system.stateVersion = "26.11";
}
