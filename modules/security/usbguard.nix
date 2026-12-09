# USBGuard: neue USB-Geräte erst nach Freigabe
# Schützt vor manipulierten USB-Sticks/-Kabeln, die sich z. B. als Tastatur ausgeben.
# Anleitung (Regeln erzeugen, Geräte freigeben): README → USBGuard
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
