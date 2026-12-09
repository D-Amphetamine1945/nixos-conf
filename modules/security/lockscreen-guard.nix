# Sperrbildschirm-Wächter: Bei gesperrtem Bildschirm zu viele falsche Passwörter oder das
# Duress-Passwort → Notabschaltung (emergency.nix), mit my.lockscreenGuard.nuke löscht das
# Duress-Passwort vorher die LUKS-Schlüsselplätze. Zählt bei hyprlock und an den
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

  # Das Duress-Passwort prüft ein root-Dienst (duress-check, unten): Nur root kann den Hash
  # lesen, und nur root darf die LUKS-Schlüssel löschen. Der Wächter reicht ihm das
  # eingegebene Passwort über diesen Socket weiter (nur dein Benutzer und root kommen ran).
  duressSocket = "/run/duress-check.sock";
  duressState = "/run/duress-check";
  # Höchstens so viele Prüfungen pro Start. Mehr gibt es nur, wenn Schadcode unter deinem
  # Benutzer über den Socket rät; dann Notabschaltung (ohne Nuke). Normal sind es höchstens
  # maxAttempts pro Sperre.
  maxChecks = 10 * lockCfg.maxAttempts;

  # Ist die Eingabe das Duress-Passwort? Liest sie von stdin (mit \0 am Ende, so liefert sie
  # pam_exec). $ARGV[0] = Datei mit dem Hash (mkpasswd). Exit 0 = ja.
  duressCheck = pkgs.writeText "duress-check.pl" ''
    use strict;
    open(my $fh, "<", $ARGV[0]) or exit 1;
    my $hash = <$fh> // "";
    close($fh);
    $hash =~ s/\s+\z//;
    local $SIG{ALRM} = sub { exit 1 };
    alarm 5;
    my $pw = do { local $/; <STDIN> } // "";
    alarm 0;
    $pw =~ s/\0.*\z//s;
    exit 1 if $hash eq "" || $pw eq "";
    my $result = crypt($pw, $hash);
    exit((defined $result && $result eq $hash) ? 0 : 1);
  '';

  # root-Dienst, eine Verbindung = eine Eingabe. Antwortet "yes" (Duress-Passwort, der
  # Rechner geht gleich aus) oder "no".
  duressHandler = pkgs.writeShellScript "duress-check" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.procps
        pkgs.perl
        pkgs.util-linux
        pkgs.cryptsetup
        config.systemd.package
      ]
    }
    umask 077

    # Nur bei gesperrtem Bildschirm
    pgrep -x hyprlock >/dev/null || { echo no; exit 0; }

    count=${duressState}/checks
    n=$(( $(cat "$count" 2>/dev/null || echo 0) + 1 ))
    echo "$n" > "$count"
    if [ "$n" -gt ${toString maxChecks} ]; then
      logger -p auth.warning -t lockscreen-guard "Duress-Passwort $n-mal geprüft, das ist ein Rateversuch – Notabschaltung"
      echo no
      systemctl start --no-block emergency-poweroff.service
      exit 0
    fi
    sleep 1 # bremst Rateversuche

    if ! perl ${duressCheck} ${config.sops.secrets."duress/password".path}; then
      echo no
      exit 0
    fi

    # Duress-Passwort: ohne Meldung im Journal. Erst antworten (der Wächter zählt dann nicht
    # weiter), dann die Verbindung schließen.
    echo yes
    exec </dev/null >/dev/null
    ${lib.optionalString lockCfg.nuke ''
      # Nuke: alle Schlüsselplätze jedes offenen LUKS-Geräts löschen. Das laufende System
      # merkt davon nichts (der Schlüssel steckt im Kernel), bis es aus ist. Danach lässt sich
      # die Platte nicht mehr entschlüsseln, auch nicht mit dem richtigen Passwort.
      for dm in /sys/block/dm-*/dm; do
        [ -r "$dm/uuid" ] || continue
        read -r uuid < "$dm/uuid"
        case "$uuid" in
          CRYPT-LUKS*) ;;
          *) continue ;;
        esac
        for dev in "''${dm%/dm}"/slaves/*; do
          [ -e "$dev" ] && cryptsetup luksErase --batch-mode "/dev/''${dev##*/}" >/dev/null 2>&1
        done
      done
    ''}
    systemctl start --no-block emergency-poweroff.service
  '';

  # Aufgerufen von PAM nach jedem FALSCHEN Passwort bei hyprlock (als dein Benutzer) und an
  # der Text-Konsole (als root). Richtige Passwörter kommen hier gar nicht an.
  lockscreenGuard = pkgs.writeShellScript "lockscreen-guard" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.procps
        pkgs.socat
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
      # Duress-Passwort: Eingabe an den root-Dienst. Auf seine Antwort warten (gut 1 s), sonst
      # käme ihm die Notabschaltung nach zu vielen Fehlversuchen evtl. zuvor.
      [ "$(timeout 15 socat -t 10 - UNIX-CONNECT:${duressSocket} 2>/dev/null)" = yes ] && exit 0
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
    nuke = lib.mkEnableOption "LUKS-Nuke: Das Duress-Passwort löscht vor dem Abschalten alle Schlüsselplätze der offenen LUKS-Geräte. Die Platte ist danach nicht mehr zu entschlüsseln, auch nicht mit dem richtigen Passwort";
  };

  config = lib.mkIf lockCfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = lockCfg.nuke -> lockCfg.duress;
            message = "my.lockscreenGuard.nuke braucht das Duress-Passwort (my.lockscreenGuard.duress = true).";
          }
        ];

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
      }

      (lib.mkIf lockCfg.duress {
        # Hash des Duress-Passworts: nur für root lesbar
        sops.secrets."duress/password" = { };

        systemd.tmpfiles.rules = [ "d ${duressState} 0700 root root -" ];

        systemd.sockets.duress-check = {
          description = "Sperrbildschirm-Wächter: Duress-Passwort an root übergeben";
          wantedBy = [ "sockets.target" ];
          listenStreams = [ duressSocket ];
          socketConfig = {
            Accept = true; # pro Verbindung ein duress-check@…
            SocketUser = username; # hyprlock prüft als dein Benutzer; root darf ohnehin
            SocketMode = "0600";
            MaxConnections = 1; # eine Prüfung nach der anderen
          };
        };

        systemd.services."duress-check@" = {
          description = "Sperrbildschirm-Wächter: Duress-Passwort prüfen";
          serviceConfig = {
            ExecStart = duressHandler;
            StandardInput = "socket";
            StandardOutput = "socket";
            StandardError = "journal";
            PrivateNetwork = true;
            NoNewPrivileges = true;
          };
        };
      })
    ]
  );
}
