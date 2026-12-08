# Backup: restic sichert ~/Documents täglich, verschlüsselt, auf ein externes Ziel.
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
  hasSecrets = builtins.pathExists ../secrets/secrets.yaml;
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
      example = "/run/media/${username}/Backup/restic";
      description = "restic-Repository: Ordner auf externer Platte, oder sftp:…, rest:…, s3:…";
    };

    mountPoint = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/media/${username}/Backup";
      description = ''
        Mountpunkt der externen Platte. Ist sie nicht eingehängt, wird das Backup
        übersprungen, statt in ein leeres Verzeichnis auf der Systemplatte zu schreiben.
      '';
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

        systemd.services.restic-backups-documents.unitConfig = lib.mkIf (cfg.mountPoint != null) {
          ConditionPathIsMountPoint = cfg.mountPoint;
        };
      })
    ]
  );
}
