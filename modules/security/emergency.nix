# Notabschaltung: sofort ausschalten
#
# Dienste werden nicht ordentlich beendet, aber alle Programme gestoppt, die Platten
# ausgehängt und die LUKS-Schlüssel aus dem RAM gelöscht (../hardening/luks-wipe.nix).
# Dauert wenige Sekunden. Ungespeichertes geht verloren, das Log-Archiv entfällt.
# Auslöser: Super+Strg+Alt+Esc (auch auf dem Sperrbildschirm), der USB-Wächter
# (usb-lock-guard.nix) und der Sperrbildschirm-Wächter (lockscreen-guard.nix).
# README → Spuren & Notfall
{ pkgs, username, ... }:
{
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
