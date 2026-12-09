# Arbeitsspeicher schützen: kein Ruhezustand (Hibernation), ptrace eingeschränkt, freigegebener
# Speicher wird überschrieben, RAM-Verschlüsselung (AMD SME).
# Hintergrund zu den Angriffen (Kaltstart, DMA): README-Security.md
{ config, lib, ... }:
{
  options.my.memoryEncryption.enable = lib.mkEnableOption "RAM-Verschlüsselung mit AMD SME (Kernel-Parameter mem_encrypt=on)" // {
    default = true;
  };

  config = {
    # ── Kein Ruhezustand (Hibernation) ──────────────────────────────────
    # Beim Ruhezustand wird der komplette Arbeitsspeicher auf die Platte geschrieben –
    # inklusive geöffneter Passwort-Datenbanken, entsperrter VeraCrypt-Container und
    # Schlüssel. Deshalb aus. Bereitschaft (Suspend-to-RAM) bleibt erlaubt.
    # protectKernelImage setzt den Kernel-Parameter "nohibernate" und sperrt zusätzlich
    # kexec (kein Austausch des laufenden Kernels zur Laufzeit).
    security.protectKernelImage = true;
    systemd.sleep.settings.Sleep = {
      AllowHibernation = "no";
      AllowHybridSleep = "no";
      AllowSuspendThenHibernate = "no";
    };

    # ── Kernel ──────────────────────────────────────────────────────────
    # Programme dürfen nur noch ihre eigenen Kindprozesse auslesen (ptrace). Sonst könnte
    # jedes Programm unter deinem Benutzer z. B. KeePassXC oder Brave in den Speicher schauen.
    # Debugger wie gdb funktionieren weiter, wenn sie das Programm selbst starten.
    boot.kernel.sysctl."kernel.yama.ptrace_scope" = 1;
    boot.kernelParams = [
      # Freigegebener Arbeitsspeicher wird sofort mit Nullen überschrieben. Beim
      # Herunterfahren gibt der Kernel den Speicher aller beendeten Programme frei –
      # Passwörter und Schlüssel bleiben so nicht im RAM liegen (wie bei Tails). Kostet ein
      # paar Prozent Leistung.
      "init_on_free=1"
    ]
    # RAM-Verschlüsselung (AMD SME): Der Speicher-Controller verschlüsselt den gesamten
    # Arbeitsspeicher mit einem Schlüssel, der bei jedem Start neu entsteht und die CPU nie
    # verlässt. Ausgebaute oder nach dem Ausschalten ausgelesene RAM-Riegel enthalten dann
    # nur unlesbare Daten (Kaltstart-Angriff), auch der zram-Swap. Muss zusätzlich im BIOS
    # an sein. Auf Intel-CPUs wirkungslos, dort heißt es TME und ist eine reine
    # BIOS-Einstellung. Einrichten, prüfen, Probleme: README-Security.md → Kaltstart
    ++ lib.optional config.my.memoryEncryption.enable "mem_encrypt=on";
  };
}
