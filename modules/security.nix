# Sicherheit: kein Ruhezustand (Hibernation), USBGuard
{ pkgs, username, ... }:
let
  # USBGuard-Rechte für deinen Benutzer: Geräte und Regeln nur ansehen und
  # Ereignisse mitlesen (für die Benachrichtigungen). Freigeben/Sperren geht nur mit sudo.
  usbguardUserAccess = pkgs.writeText "usbguard-ipc-${username}" ''
    Devices=list,listen
    Policy=list
    Exceptions=listen
  '';
in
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
}
