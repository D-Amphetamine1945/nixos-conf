# Logs beim Herunterfahren sichern: Login-Zeiten, WLAN-Verbindungen, USB-Ereignisse und
# Shell-Verläufe der laufenden Sitzung (alles nur im RAM, siehe ../hardening/traces.nix) werden
# zusammengefasst, komprimiert, mit dem Log-Schlüssel (&logs in .sops.yaml) verschlüsselt
# und nach MEGA hochgeladen. Entschlüsseln kann sie nur, wer dessen privaten Teil hat.
#
# Ablauf: Archiv → /var/lib/log-archive/outbox (verschlüsselt) → Upload → löschen.
# Klappt der Upload nicht (offline, Mullvad getrennt …), bleibt es dort und geht beim
# nächsten Herunterfahren mit. Notabschaltungen (../security/emergency.nix) überspringen das bewusst.
# Lesen: README → Spuren & Notfall
{
  config,
  lib,
  pkgs,
  ...
}:
let
  host = config.networking.hostName;
  megaFolder = "${config.my.mega.folder}/logs"; # neben dem Dokumente-Backup, siehe mega.nix
  outbox = "/var/lib/log-archive/outbox";

  # Öffentlicher Log-Schlüssel aus .sops.yaml (&logs) – alle öffentlichen Schlüssel an einem Ort
  logKey =
    let
      found = lib.findFirst (m: m != null) null (
        map (builtins.match "[[:space:]]*- &logs (age1[0-9a-z]+)[[:space:]]*") (
          lib.splitString "\n" (builtins.readFile ../../.sops.yaml)
        )
      );
    in
    if found == null then
      throw "log-archive: kein öffentlicher Schlüssel bei &logs in .sops.yaml gefunden"
    else
      builtins.head found;

  archive = pkgs.writeShellScript "log-archive" ''
    set -u
    # Nur beim echten Herunterfahren/Neustart – nicht bei `systemctl stop` o. Ä.
    if [ "$(systemctl is-system-running)" != stopping ]; then
      echo "Kein Herunterfahren – übersprungen"
      exit 0
    fi
    umask 077

    # ── 1. Zusammenfassen ──
    work=$(mktemp -d /run/log-archive/work.XXXXXX)
    j() { journalctl -b --no-pager -o short-iso "$@" 2>/dev/null || true; }
    {
      echo "Rechner:        ${host}"
      echo "Gestartet:      $(uptime -s)"
      echo "Heruntergefahren: $(date '+%F %T')"
    } > "$work/info.txt"
    { j --facility=auth,authpriv; j -u systemd-logind; } > "$work/logins.log"
    j -u NetworkManager --grep 'Activation: starting connection|Connected to wireless network|state change: .* -> (activated|disconnected|failed)|new lease' \
      > "$work/wifi.log"
    { j -u usbguard; j -t usb-lock-guard; } > "$work/usb.log"
    cp -r /run/session-history "$work/history" 2>/dev/null || true # siehe ../hardening/traces.nix

    # ── 2. Komprimieren + verschlüsseln (Text schrumpft mit zstd -19 auf wenige KB) ──
    mkdir -p ${outbox}
    name="$(date +%F_%H-%M-%S).tar.zst.age"
    if tar -C "$work" -cf - . | zstd -19 -q | age -r "${logKey}" > "${outbox}/$name.part"; then
      mv "${outbox}/$name.part" "${outbox}/$name"
    else
      echo "Archiv fehlgeschlagen" >&2
      rm -f "${outbox}/$name.part"
    fi
    rm -rf "$work"

    # ── 3. Hochladen (auch ältere, beim letzten Mal nicht hochgeladene) ──
    ls ${outbox}/*.age >/dev/null 2>&1 || exit 0
    # MEGAcmd legt Sitzung und Cache in $HOME ab – hier im RAM, nichts davon auf der Platte.
    # (Die Session-ID steht kurz in der Prozessliste; beim Herunterfahren vertretbar.)
    export HOME=/run/log-archive
    if ! timeout 60 mega-login "$(cat ${config.sops.secrets."mega/session".path})" >/dev/null 2>&1; then
      echo "MEGA-Anmeldung fehlgeschlagen – Upload beim nächsten Herunterfahren" >&2
      exit 0
    fi
    for f in ${outbox}/*.age; do
      if timeout 45 mega-put -c "$f" "${megaFolder}/" >/dev/null 2>&1; then
        rm -f "$f"
        echo "Hochgeladen: $(basename "$f")"
      else
        echo "Upload fehlgeschlagen: $(basename "$f") – nächstes Mal" >&2
      fi
    done
    # Lokal abmelden, die Sitzung bei MEGA aber gültig lassen
    timeout 15 mega-logout --keep-session >/dev/null 2>&1 || true
  '';
in
{
  systemd.services.log-archive = {
    description = "Logs beim Herunterfahren verschlüsselt sichern und zu MEGA hochladen";
    wantedBy = [ "multi-user.target" ];
    # Beim Herunterfahren wird in umgekehrter Reihenfolge gestoppt: Dieser Dienst läuft
    # also, solange Netzwerk, DNS und Mullvad noch da sind.
    after = [
      "network.target"
      "NetworkManager.service"
      "systemd-resolved.service"
      "mullvad-daemon.service"
    ];
    # Bei `rebuild` nicht neu starten – sonst liefe das Archiv beim Umschalten
    restartIfChanged = false;
    path = [
      config.systemd.package
      pkgs.coreutils
      pkgs.gnutar
      pkgs.zstd
      pkgs.age
      pkgs.megacmd
    ];
    # Eingeschränkt wie der Backup-Spiegel (mega.nix)
    serviceConfig = config.my.mega.serviceHardening // {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = archive;
      TimeoutStopSec = "150s";
      RuntimeDirectory = "log-archive"; # /run/log-archive: Arbeitsordner, MEGAcmd-Daten
      StateDirectory = "log-archive"; # /var/lib/log-archive: nur verschlüsselte Archive
      # Einziges Sonderrecht: fremde Dateien lesen. Die Verläufe in /run/session-history
      # gehören deinem Benutzer (0700), root käme sonst nicht heran.
      CapabilityBoundingSet = [ "CAP_DAC_READ_SEARCH" ];
    };
  };
}
