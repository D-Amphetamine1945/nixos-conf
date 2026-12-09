# Sicherheit: kein Ruhezustand (Hibernation), USBGuard, Kernel-Härtung, Notabschaltung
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
in
{
  options.my.usbLockGuard.enable = lib.mkEnableOption "Notabschaltung, wenn bei gesperrtem Bildschirm ein USB-Gerät angesteckt oder abgezogen wird" // {
    default = true;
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
      # Freigegebener Arbeitsspeicher wird sofort mit Nullen überschrieben. Beim Herunterfahren
      # gibt der Kernel den Speicher aller beendeten Programme frei – Passwörter und Schlüssel
      # bleiben so nicht im RAM liegen (wie bei Tails). Kostet ein paar Prozent Leistung.
      boot.kernelParams = [ "init_on_free=1" ];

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

      # ── Notabschaltung ──────────────────────────────────────────────────
      # Sofort ausschalten: Dienste werden nicht ordentlich beendet, aber alle Programme
      # gestoppt, die Platten ausgehängt und die LUKS-Schlüssel aus dem RAM gelöscht.
      # Dauert wenige Sekunden. Ungespeichertes geht verloren, das Log-Archiv entfällt.
      # Auslöser: Super+Strg+Alt+Esc (auch auf dem Sperrbildschirm) und der USB-Wächter.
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
  ];
}
