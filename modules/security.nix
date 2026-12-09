# Sicherheit: kein Ruhezustand (Hibernation), USBGuard, Kernel-Härtung, RAM-Verschlüsselung,
# LUKS-Schlüssel beim Ausschalten löschen, Notabschaltung, USB- und Sperrbildschirm-Wächter
# Hintergrund zu den Angriffen (Kaltstart, DMA): README-Security.md
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # USBGuard-Rechte für deinen Benutzer: Geräte und Regeln nur ansehen und
  # Ereignisse mitlesen (für die Benachrichtigungen). Freigeben/Sperren geht nur mit sudo.
  usbguardUserAccess = pkgs.writeText "usbguard-ipc-${username}" ''
    Devices=list,listen
    Policy=list
    Exceptions=listen
  '';

  # ── USB-Wächter (siehe unten) ──
  guardState = "/run/usb-lock-guard";
  resumeGrace = 60; # Sekunden nach dem Aufwachen, in denen sich Geräte neu anmelden dürfen
  # Ein Gerät = Anschluss (z. B. 1-2.3) + Hersteller, Produkt, Seriennummer
  deviceId = ''
    device_id() { echo "''${1##*/} $(cat "$1/idVendor" "$1/idProduct" "$1/serial" 2>/dev/null | tr '\n' ' ')"; }
  '';
  usbLockGuard = pkgs.writeShellScript "usb-lock-guard" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.procps
        pkgs.util-linux
        config.systemd.package
      ]
    }
    ${deviceId}
    # Nur bei gesperrtem Bildschirm
    pgrep -x hyprlock >/dev/null || exit 0

    resumed=$(cat ${guardState}/resumed 2>/dev/null || echo 0)
    if [ -e ${guardState}/sleeping ] || [ $(( $(date +%s) - resumed )) -lt ${toString resumeGrace} ]; then
      # Aufwachen aus der Bereitschaft: Alle Geräte melden sich neu an. Zählt nur ein Gerät,
      # das vor dem Einschlafen nicht da war.
      [ "$ACTION" = add ] || exit 0
      grep -qxF "$(device_id "/sys$DEVPATH")" ${guardState}/before-sleep 2>/dev/null && exit 0
    fi

    logger -p auth.warning -t usb-lock-guard "USB-Gerät bei gesperrtem Bildschirm ($ACTION ''${DEVPATH##*/}) – Notabschaltung"
    systemctl start --no-block emergency-poweroff.service
  '';

  # ── LUKS-Schlüssel beim Ausschalten löschen (siehe unten) ──
  # Läuft als letzter Schritt im RAM-System (/run/initramfs), kurz vor dem Ausschalten.
  # Normalerweise ist die Systempartition dann schon ausgehängt und ihr LUKS-Gerät
  # geschlossen, und das Skript findet nichts mehr. Ist ein LUKS-Gerät trotzdem noch offen
  # (Aushängen fehlgeschlagen), löscht luksSuspend seinen Schlüssel aus dem Kernel.
  luksWipe = pkgs.writeShellScript "luks-wipe" ''
    for dm in /sys/block/dm-*/dm; do
      [ -r "$dm/uuid" ] || continue
      read -r uuid < "$dm/uuid"
      case "$uuid" in
        CRYPT-LUKS*)
          read -r name < "$dm/name"
          if ${pkgs.cryptsetup}/bin/cryptsetup --disable-locks luksSuspend "$name"; then
            echo "luks-wipe: Schlüssel von $name gelöscht" > /dev/kmsg 2>/dev/null
          fi
          ;;
      esac
    done
    exit 0
  '';

  # ── Sperrbildschirm-Wächter (siehe unten) ──
  lockCfg = config.my.lockscreenGuard;
  lockState = "/run/lockscreen-guard";

  # Ist das eingegebene Passwort das Duress-Passwort? pam_exec (expose_authtok) liefert es auf
  # stdin, mit \0 am Ende. $ARGV[0] = Datei mit dem Hash (mkpasswd). Exit 0 = ja.
  duressCheck = pkgs.writeText "duress-check.pl" ''
    use strict;
    open(my $fh, "<", $ARGV[0]) or exit 1;
    my $hash = <$fh> // "";
    close($fh);
    $hash =~ s/\s+\z//;
    my $pw = do { local $/; <STDIN> } // "";
    $pw =~ s/\0.*\z//s;
    exit 1 if $hash eq "" || $pw eq "";
    my $result = crypt($pw, $hash);
    exit((defined $result && $result eq $hash) ? 0 : 1);
  '';

  # Aufgerufen von PAM nach jedem FALSCHEN Passwort bei hyprlock (als dein Benutzer) und an
  # der Text-Konsole (als root). Richtige Passwörter kommen hier gar nicht an.
  lockscreenGuard = pkgs.writeShellScript "lockscreen-guard" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.procps
        pkgs.perl
        pkgs.util-linux
        config.systemd.package
      ]
    }
    umask 077

    # Nur bei gesperrtem Bildschirm. Gezählt wird pro Sperre (hyprlock-Prozess: PID +
    # Startzeit) – nach dem Entsperren beginnt die nächste Sperre wieder bei 0.
    lock=$(pgrep -xo hyprlock) || exit 0
    instance="$lock-$(cut -d' ' -f22 "/proc/$lock/stat" 2>/dev/null)"

    poweroff_now() {
      systemctl start --no-block emergency-poweroff.service
      exit 0
    }
    ${lib.optionalString lockCfg.duress ''
      # Duress-Passwort: sofort aus, ohne Meldung im Journal
      perl ${duressCheck} ${config.sops.secrets."duress/password".path} && poweroff_now
    ''}
    # Fehlversuch merken: eine Datei pro Versuch. hyprlock läuft als dein Benutzer, die
    # Text-Konsole als root – beide dürfen hier Dateien anlegen und löschen.
    mktemp "${lockState}/$instance.XXXXXX" >/dev/null || exit 0
    for f in ${lockState}/*; do
      case "''${f##*/}" in
        "$instance".*) ;;
        *) rm -f "$f" ;; # Versuche früherer Sperren
      esac
    done
    set -- ${lockState}/"$instance".*
    if [ $# -ge ${toString lockCfg.maxAttempts} ]; then
      logger -p auth.warning -t lockscreen-guard "$# falsche Passwörter bei gesperrtem Bildschirm – Notabschaltung"
      poweroff_now
    fi
  '';
in
{
  options.my = {
    usbLockGuard.enable = lib.mkEnableOption "Notabschaltung, wenn bei gesperrtem Bildschirm ein USB-Gerät angesteckt oder abgezogen wird" // {
      default = true;
    };

    memoryEncryption.enable = lib.mkEnableOption "RAM-Verschlüsselung mit AMD SME (Kernel-Parameter mem_encrypt=on)" // {
      default = true;
    };

    lockscreenGuard = {
      enable = lib.mkEnableOption "Notabschaltung nach zu vielen falschen Passwörtern bei gesperrtem Bildschirm" // {
        default = true;
      };
      maxAttempts = lib.mkOption {
        type = lib.types.ints.positive;
        default = 5;
        description = "Falsche Passwörter pro Sperre (hyprlock und Text-Konsolen zusammen), dann Notabschaltung.";
      };
      duress = lib.mkEnableOption "Duress-Passwort (Hash in secrets.yaml unter duress/password): bei gesperrtem Bildschirm eingegeben, geht der Rechner sofort aus";
    };
  };

  config = lib.mkMerge [
    {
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

      # ── USBGuard: neue USB-Geräte erst nach Freigabe ────────────────────
      # Schützt vor manipulierten USB-Sticks/-Kabeln, die sich z. B. als Tastatur ausgeben.
      # Anleitung (Regeln erzeugen, Geräte freigeben): README → USBGuard
      services.usbguard = {
        enable = true;
        # Beim Start schon angesteckte Geräte (Tastatur, Maus …) sind erlaubt, damit du dich
        # nicht aussperrst. Später eingesteckte Geräte werden blockiert, außer eine Regel in
        # /var/lib/usbguard/rules.conf erlaubt sie.
        # Strenger, sobald die Regeln erzeugt sind (README): "apply-policy" – dann zählen auch
        # beim Booten nur noch die Regeln.
        presentDevicePolicy = "allow";
        implicitPolicyTarget = "block";
        # Regeln NICHT hier per `rules` festlegen: das macht die Regeldatei schreibgeschützt,
        # und `usbguard allow-device -p` könnte nichts mehr dauerhaft eintragen.
      };

      systemd.services.usbguard.preStart = ''
        install -m 600 ${usbguardUserAccess} /var/lib/usbguard/IPCAccessControl.d/${username}
      '';

      # Benachrichtigung, wenn ein Gerät blockiert wurde (sonst passiert beim Einstecken einfach nichts)
      systemd.user.services.usbguard-notifier = {
        description = "USBGuard: Benachrichtigung bei blockierten Geräten";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${pkgs.usbguard-notifier}/bin/usbguard-notifier";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };

      # ── LUKS-Schlüssel beim Ausschalten löschen ─────────────────────────
      # Solange die Systempartition eingehängt ist, kann der Kernel ihr LUKS-Gerät nicht
      # schließen, und der Schlüssel bliebe bis zum Stromverlust im RAM. Deshalb wechselt
      # systemd ganz am Ende des Herunterfahrens in ein kleines System im RAM
      # (/run/initramfs), hängt von dort die Platte aus und schließt das LUKS-Gerät. Der
      # Kernel überschreibt dabei den Schlüssel. Danach luksWipe (oben) als Rückfallebene.
      # NixOS baut dieses RAM-System sonst erst beim normalen Herunterfahren – die
      # Notabschaltung (poweroff-force) überspringt diesen Schritt. Deshalb schon beim Booten
      # bauen; kostet einige zig MB RAM. Prüfen: ls /run/initramfs/shutdown
      systemd.shutdownRamfs = {
        enable = true;
        contents."/etc/systemd/system-shutdown/luks-wipe".source = luksWipe;
        storePaths = [ "${pkgs.cryptsetup}/bin/cryptsetup" ];
      };
      systemd.services.generate-shutdown-ramfs.wantedBy = [ "multi-user.target" ];

      # ── Notabschaltung ──────────────────────────────────────────────────
      # Sofort ausschalten: Dienste werden nicht ordentlich beendet, aber alle Programme
      # gestoppt, die Platten ausgehängt und die LUKS-Schlüssel aus dem RAM gelöscht (siehe
      # oben). Dauert wenige Sekunden. Ungespeichertes geht verloren, das Log-Archiv entfällt.
      # Auslöser: Super+Strg+Alt+Esc (auch auf dem Sperrbildschirm), der USB-Wächter und der
      # Sperrbildschirm-Wächter.
      systemd.services.emergency-poweroff = {
        description = "Notabschaltung";
        # Auch während eines normalen Herunterfahrens startbar (z. B. beim MEGA-Upload)
        unitConfig = {
          DefaultDependencies = false;
          SuccessAction = "poweroff-force";
          FailureAction = "poweroff-force";
        };
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.coreutils}/bin/true";
        };
      };

      # Dein Benutzer darf die Notabschaltung ohne Passwort starten (sonst nur root)
      security.polkit.enable = true;
      security.polkit.extraConfig = ''
        polkit.addRule(function (action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              action.lookup("unit") == "emergency-poweroff.service" &&
              action.lookup("verb") == "start" &&
              subject.user == "${username}") {
            return polkit.Result.YES;
          }
        });
      '';
    }

    # ── USB-Wächter ─────────────────────────────────────────────────────
    # Wird bei gesperrtem Bildschirm (hyprlock) ein USB-Gerät angesteckt oder abgezogen:
    # Notabschaltung. Gegen Zugriff auf den laufenden, gesperrten Rechner (Maus-Jiggler,
    # Forensik-Hardware). Fehlalarme und Abschalten: README → Spuren & Notfall
    (lib.mkIf config.my.usbLockGuard.enable {
      services.udev.extraRules = ''
        ACTION=="add|remove", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="${usbLockGuard}"
      '';

      systemd.tmpfiles.rules = [ "d ${guardState} 0700 root root -" ];

      # Bereitschaft: Geräteliste vor dem Einschlafen merken, beim Aufwachen die Zeit notieren
      systemd.services.usb-lock-guard-sleep = {
        description = "USB-Wächter: Geräte vor der Bereitschaft merken";
        wantedBy = [ "sleep.target" ];
        before = [ "sleep.target" ];
        unitConfig.StopWhenUnneeded = true; # → Stopp (preStop) beim Aufwachen
        path = [ pkgs.coreutils ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          ${deviceId}
          for d in /sys/bus/usb/devices/*; do
            if [ -e "$d/idVendor" ]; then device_id "$d"; fi
          done > ${guardState}/before-sleep
          touch ${guardState}/sleeping
        '';
        preStop = ''
          date +%s > ${guardState}/resumed
          rm -f ${guardState}/sleeping
        '';
      };
    })

    # ── Sperrbildschirm-Wächter ─────────────────────────────────────────
    # Bei gesperrtem Bildschirm: zu viele falsche Passwörter oder das Duress-Passwort →
    # Notabschaltung. Zählt bei hyprlock und an den Text-Konsolen (Strg+Alt+F2 …), die auch
    # bei gesperrtem Bildschirm erreichbar sind. Bedienung: README → Sperrbildschirm-Wächter
    (lib.mkIf lockCfg.enable {
      # Direkt hinter der Passwortprüfung (pam_unix): Nur wenn sie fehlschlägt, läuft das
      # Skript, mit dem eingegebenen Passwort auf stdin. "optional": Am Ergebnis der Anmeldung
      # ändert es nichts – das richtige Passwort entsperrt immer.
      security.pam.services = lib.genAttrs [ "hyprlock" "login" ] (service: {
        rules.auth.lockscreen-guard = {
          order = config.security.pam.services.${service}.rules.auth.unix.order + 10;
          control = "optional";
          modulePath = "${config.security.pam.package}/lib/security/pam_exec.so";
          args = [
            "quiet"
            "expose_authtok"
            "${lockscreenGuard}"
          ];
        };
      });

      systemd.tmpfiles.rules = [ "d ${lockState} 0700 ${username} users -" ];

      # Hash des Duress-Passworts. Für deinen Benutzer lesbar, weil hyprlock als dein Benutzer
      # prüft. (Ein Programm unter deinem Konto erfährt daraus nur, dass es eines gibt.)
      sops.secrets."duress/password" = lib.mkIf lockCfg.duress { owner = username; };
    })
  ];
}
