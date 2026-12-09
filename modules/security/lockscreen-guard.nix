# Sperrbildschirm-Wächter: Bei gesperrtem Bildschirm zu viele falsche Passwörter oder das
# Duress-Passwort → Notabschaltung (emergency.nix). Zählt bei hyprlock und an den
# Text-Konsolen (Strg+Alt+F2 …), die auch bei gesperrtem Bildschirm erreichbar sind.
# Bedienung: README → Sperrbildschirm-Wächter
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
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
  options.my.lockscreenGuard = {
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

  config = lib.mkIf lockCfg.enable {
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
  };
}
