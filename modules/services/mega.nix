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
  options.my.mega = {
    folder = lib.mkOption {
      type = lib.types.str;
      default = "/Backups/${config.networking.hostName}";
      example = "/Dokumente/Sicherung";
      description = "Ordner in MEGA für Dokumente-Backup (documents/) und Log-Archiv (logs/).";
    };

    # Beide Dienste führen MEGAcmd als root aus, und MEGAcmd verarbeitet Daten von MEGAs
    # Servern. Eine Lücke darin hieße sonst sofort volle Root-Rechte. So eingeschränkt darf der
    # Dienst nur lesen, nur in seine eigenen Ordner (RuntimeDirectory/StateDirectory) und ein
    # eigenes /tmp schreiben, und root hat darin keine Sonderrechte (Capabilities).
    # Prüfen: systemd-analyze security restic-mega-mirror bzw. log-archive
    serviceHardening = lib.mkOption {
      type = lib.types.attrs;
      internal = true;
      readOnly = true;
      description = "systemd-Einschränkungen für die root-Dienste mit MEGAcmd (serviceConfig).";
      default = {
        ProtectSystem = "strict"; # alles schreibgeschützt außer den eigenen Ordnern
        ProtectHome = true; # /home, /root und /run/user unsichtbar
        PrivateTmp = true;
        PrivateDevices = true;
        CapabilityBoundingSet = ""; # root ohne Sonderrechte: liest nur, was root gehört
        NoNewPrivileges = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectProc = "invisible";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        SystemCallArchitectures = "native";
        # Internet, lokale Sockets (mega-* ↔ mega-cmd-server), Netlink (Netzwerk-Infos)
        RestrictAddressFamilies = [
          "AF_UNIX"
          "AF_INET"
          "AF_INET6"
          "AF_NETLINK"
        ];
      };
    };
  };

  config.sops.secrets."mega/session" = { };
}
