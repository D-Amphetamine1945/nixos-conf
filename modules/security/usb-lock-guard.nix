# USB-Wächter: Wird bei gesperrtem Bildschirm (hyprlock) ein USB-Gerät angesteckt oder
# abgezogen → Notabschaltung (emergency.nix). Gegen Zugriff auf den laufenden, gesperrten
# Rechner (Maus-Jiggler, Forensik-Hardware). Fehlalarme und Abschalten: README → USB-Wächter
{
  config,
  lib,
  pkgs,
  ...
}:
let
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

  config = lib.mkIf config.my.usbLockGuard.enable {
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
  };
}
