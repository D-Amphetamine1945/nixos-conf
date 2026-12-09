# MEGA: ein gemeinsamer Ordner für das Dokumente-Backup (backup.nix) und das Log-Archiv
# (log-archive.nix). Anmeldung per Session-ID aus secrets.yaml (mega/session).
#
#   <my.mega.folder>/documents   restic-Repository (von restic verschlüsselt)
#   <my.mega.folder>/logs        Log-Archive (mit dem Log-Schlüssel verschlüsselt)
#
# MEGAcmd legt Sitzung, Cache (Datei- und Ordnernamen deines MEGA-Kontos) und sein Log in
# $HOME/.megaCmd ab. Die Dienste setzen HOME deshalb auf einen Ordner im RAM.
{ config, lib, ... }:
{
  options.my.mega.folder = lib.mkOption {
    type = lib.types.str;
    default = "/Backups/${config.networking.hostName}";
    example = "/Dokumente/Sicherung";
    description = "Ordner in MEGA für Dokumente-Backup (documents/) und Log-Archiv (logs/).";
  };

  config.sops.secrets."mega/session" = { };
}
