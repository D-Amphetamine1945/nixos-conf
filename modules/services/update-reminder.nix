# Erinnerung an Updates: Bei jedem Anmelden prüfen, wie alt der Paketstand ist, und ab
# my.updateReminder.days Tagen eine Benachrichtigung zeigen. Ein Browser oder Kernel ohne
# aktuelle Sicherheits-Updates ist das wahrscheinlichste Einfallstor.
#
# Gemessen wird am Datum des nixpkgs-Stands in flake.lock (inputs.nixpkgs.lastModified), beim
# Bauen eingesetzt. Zur Laufzeit liest das Skript also nichts aus dem Repo. Direkt nach
# `update` ist der Stand meist schon ein paar Tage alt: So lange braucht nixos-unstable, bis
# alles gebaut und getestet ist.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.updateReminder;

  reminder = pkgs.writeShellScript "update-reminder" ''
    age=$(( ($(${pkgs.coreutils}/bin/date +%s) - ${toString inputs.nixpkgs.lastModified}) / 86400 ))
    [ "$age" -ge ${toString cfg.days} ] || exit 0

    # Direkt nach dem Anmelden läuft der Benachrichtigungsdienst evtl. noch nicht
    for _ in $(${pkgs.coreutils}/bin/seq 10); do
      ${pkgs.libnotify}/bin/notify-send -a Updates -i software-update-available \
        "Updates fällig" \
        "Der Paketstand ist $age Tage alt. Aktualisieren im Terminal: update" && exit 0
      ${pkgs.coreutils}/bin/sleep 3
    done
    exit 1
  '';
in
{
  options.my.updateReminder.days = lib.mkOption {
    type = lib.types.ints.unsigned;
    default = 14;
    description = "Ab so vielen Tagen Alter des Paketstands (nixpkgs in flake.lock) beim Anmelden an Updates erinnern. 0 = nie.";
  };

  config = lib.mkIf (cfg.days > 0) {
    systemd.user.services.update-reminder = {
      description = "Erinnerung, wenn der Paketstand alt ist";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = reminder;
      };
    };
  };
}
