# Backup: restic sichert ~/Documents täglich, verschlüsselt und mit Versionen, in ein
# Repository auf der (LUKS-verschlüsselten) Systemplatte. Danach wird es nach MEGA gespiegelt
# (my.mega.folder/documents, siehe mega.nix). MEGA bekommt nur, was restic schon verschlüsselt hat.
# Einstellungen: hosts/desktop/default.nix (my.backup), Anleitung: README → Backup
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  cfg = config.my.backup;
  hasSecrets = builtins.pathExists ../../secrets/secrets.yaml;
  megaRepo = "${config.my.mega.folder}/documents";

  # Spiegelt das lokale Repository nach MEGA: lädt fehlende Dateien hoch und löscht dort,
  # was restic beim Aufräumen (prune) lokal gelöscht hat. restic-Dateien ändern sich nie
  # und heißen nach ihrem Inhalt – der Dateiname genügt zum Vergleichen.
  mirror = pkgs.writeShellScript "restic-mega-mirror" ''
    set -u
    umask 077
    repo=${lib.escapeShellArg cfg.repository}
    remote=${lib.escapeShellArg megaRepo}
    work="$RUNTIME_DIRECTORY" # im RAM
    # MEGAcmd legt Sitzung, Cache und Log in $HOME ab – hier im RAM, nichts davon auf der Platte
    export HOME="$work"

    if [ ! -f "$repo/config" ]; then
      echo "Kein restic-Repository in $repo" >&2
      exit 1
    fi

    # Lokale Dateien, ohne Sperr- und halbfertige Dateien. Sortiert ergibt das config, data,
    # index, keys, snapshots: dieselbe Reihenfolge, in der restic schreibt. Bricht der Upload
    # ab, ist der Stand bei MEGA trotzdem lesbar (nur ohne die neuesten Snapshots).
    (cd "$repo" && find config data index keys snapshots -type f ! -name '*-tmp-*' 2>/dev/null) |
      LC_ALL=C sort > "$work/local"

    # (Die Session-ID steht dabei kurz in der Prozessliste.)
    if ! timeout 120 mega-login "$(cat ${config.sops.secrets."mega/session".path})" >/dev/null 2>&1; then
      echo "MEGA-Anmeldung fehlgeschlagen (offline? Mullvad getrennt?) – nächster Versuch beim nächsten Backup" >&2
      exit 1
    fi
    # Lokal abmelden, die Sitzung bei MEGA aber gültig lassen
    trap 'timeout 15 mega-logout --keep-session >/dev/null 2>&1' EXIT

    mega-mkdir -p "$remote" >/dev/null 2>&1 # meldet einen Fehler, wenn es ihn schon gibt
    if ! timeout 600 mega-find "$remote" --type=f > "$work/remote.raw"; then
      echo "Inhalt von $remote in MEGA nicht lesbar" >&2
      exit 1
    fi
    awk -v p="$remote/" 'index($0, p) == 1 { print substr($0, length(p) + 1) }' "$work/remote.raw" |
      LC_ALL=C sort > "$work/remote"

    # ── 1. Hochladen, was bei MEGA fehlt ──
    failed=0
    uploaded=0
    while IFS= read -r f; do
      case "$f" in
        */*) dest="$remote/''${f%/*}/" ;;
        *) dest="$remote/" ;;
      esac
      if timeout 1800 mega-put -c "$repo/$f" "$dest" >/dev/null 2>&1; then
        uploaded=$((uploaded + 1))
      else
        echo "Upload fehlgeschlagen: $f" >&2
        failed=1
      fi
    done < <(LC_ALL=C comm -23 "$work/local" "$work/remote")
    echo "Hochgeladen: $uploaded Dateien"

    # ── 2. Bei MEGA löschen, was lokal nicht mehr existiert ──
    # Nur wenn alles hochgeladen ist – sonst könnte der Stand bei MEGA unvollständig werden.
    # Snapshots zuerst, Daten zuletzt (umgekehrte Sortierung).
    [ "$failed" = 0 ] || exit 1
    LC_ALL=C comm -13 "$work/local" "$work/remote" | LC_ALL=C sort -r > "$work/delete"
    total=$(wc -l < "$work/remote")
    obsolete=$(wc -l < "$work/delete")
    # Schutz: Fehlt lokal plötzlich mehr als die Hälfte (Repository beschädigt oder gelöscht),
    # bleibt die Kopie bei MEGA unangetastet.
    if [ "$obsolete" -gt 0 ] && [ $((obsolete * 2)) -gt "$total" ]; then
      echo "Lokal fehlen $obsolete von $total Dateien – bei MEGA wird nichts gelöscht. Repository prüfen: README → Backup" >&2
      exit 1
    fi
    while IFS= read -r f; do
      timeout 120 mega-rm -f "$remote/$f" >/dev/null 2>&1 || echo "Löschen fehlgeschlagen: $f" >&2
    done < "$work/delete"
    echo "Bei MEGA gelöscht: $obsolete Dateien"
  '';
in
{
  options.my.backup = {
    enable = lib.mkEnableOption "tägliches restic-Backup";

    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "/home/${username}/Documents" ];
      description = "Was gesichert wird.";
    };

    repository = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/restic/documents";
      example = "/run/media/${username}/Backup/restic";
      description = ''
        restic-Repository. Standard: auf der Systemplatte, von dort nach MEGA gespiegelt.
        Auch möglich: Ordner auf externer Platte (dann mountPoint setzen), sftp:…, rest:…, s3:…
        Nicht unter /home: Der Spiegel nach MEGA sieht /home nicht (mega.nix).
      '';
    };

    mountPoint = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/media/${username}/Backup";
      description = ''
        Nur für ein Repository auf externer Platte: deren Mountpunkt. Ist sie nicht
        eingehängt, wird das Backup übersprungen, statt in ein leeres Verzeichnis auf der
        Systemplatte zu schreiben.
      '';
    };

    mega = lib.mkEnableOption "Spiegeln des Repositorys nach MEGA (my.mega.folder/documents)" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        warnings = lib.optional (!hasSecrets) (
          "my.backup ist eingeschaltet, aber secrets/secrets.yaml fehlt – das Backup bleibt aus, "
          + "bis dort restic/password steht (siehe secrets/README.md)."
        );
        environment.systemPackages = [ pkgs.restic ];
      }

      (lib.mkIf hasSecrets {
        sops.secrets."restic/password" = { };

        services.restic.backups.documents = {
          inherit (cfg) paths repository;
          passwordFile = config.sops.secrets."restic/password".path;
          initialize = true; # legt das Repository beim ersten Lauf an
          timerConfig = {
            OnCalendar = "daily";
            Persistent = true; # verpasste Läufe (Rechner war aus) nachholen
          };
          # Aufbewahrung: 7 tägliche, 4 wöchentliche, 12 monatliche Stände
          pruneOpts = [
            "--keep-daily 7"
            "--keep-weekly 4"
            "--keep-monthly 12"
          ];
        };

        systemd.services.restic-backups-documents = {
          unitConfig = lib.mkIf (cfg.mountPoint != null) {
            ConditionPathIsMountPoint = cfg.mountPoint;
          };
          # Nach jedem erfolgreichen Backup nach MEGA spiegeln
          onSuccess = lib.mkIf cfg.mega [ "restic-mega-mirror.service" ];
        };
      })

      (lib.mkIf (hasSecrets && cfg.mega) {
        assertions = [
          {
            assertion = lib.hasPrefix "/" cfg.repository;
            message = "my.backup.mega spiegelt nur ein lokales Repository (my.backup.repository = \"/…\").";
          }
        ];

        systemd.services.restic-mega-mirror = {
          description = "restic-Repository nach MEGA spiegeln";
          wants = [ "network-online.target" ];
          after = [
            "network-online.target"
            "mullvad-daemon.service"
          ];
          path = [
            pkgs.coreutils
            pkgs.findutils
            pkgs.gawk
            pkgs.megacmd
          ];
          # Eingeschränkt (mega.nix): liest nur das Repository, sieht /home nicht
          serviceConfig = config.my.mega.serviceHardening // {
            Type = "oneshot";
            ExecStart = mirror;
            RuntimeDirectory = "restic-mega-mirror"; # /run/…: MEGAcmd-Daten, Dateilisten
            RuntimeDirectoryMode = "0700";
            Nice = 10;
            IOSchedulingClass = "idle";
          };
        };
      })
    ]
  );
}
