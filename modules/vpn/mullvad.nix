# Mullvad VPN: verbindet beim Booten, Lockdown-Modus, Multihop
# Bei aktiver Verbindung setzt Mullvad seinen eigenen DNS (kein Leak).
# Kill-Switch für VMs: ../programs/vms.nix, company_vpn an Mullvad vorbei: company-vpn.nix
{ config, ... }:
{
  services.mullvad-vpn = {
    enable = true; # Daemon + CLI (`mullvad`)
    gui.enable = true; # Desktop-App (`mullvad-vpn`)
  };

  # Kontonummer: secrets/secrets.yaml → mullvad/account
  sops.secrets."mullvad/account" = { };

  # Beim Booten, noch vor dem Login: Standard-Einstellungen setzen, bei Bedarf mit der
  # Kontonummer aus sops anmelden, verbinden.
  # Die Einstellungen liegen in Mullvads eigener Config. Dieser Dienst setzt sie bei jedem
  # Start neu – Änderungen in der App gelten also bis zum nächsten Neustart.
  #   Automatisch verbinden: an
  #   Lockdown-Modus: an – ohne Tunnel gar kein Internet, auch nicht nach manuellem Trennen
  #     (Mullvads eingebauter Kill-Switch greift sonst nur bei Verbindungsabbrüchen).
  #     WLAN mit Login-Seite (Hotel, Bahn): kurz `mullvad lockdown-mode set off`, anmelden,
  #     verbinden, wieder `on` – oder neu starten.
  #   Multihop: an – erster Hop Frankfurt, zweiter Hop (Ausgang) zufällig, weltweit
  systemd.services.mullvad-autoconnect = {
    description = "Mullvad: Standard-Einstellungen, anmelden, verbinden";
    wantedBy = [ "multi-user.target" ];
    after = [ "mullvad-daemon.service" ];
    requires = [ "mullvad-daemon.service" ];
    path = [ config.services.mullvad-vpn.package ];
    serviceConfig.Type = "oneshot";
    script = ''
      # Nur anmelden, wenn Mullvad abgemeldet ist: Jedes Login registriert ein neues Gerät
      # (höchstens 5 pro Konto). Ein auf der Website entferntes Gerät ("revoked") meldet
      # sich bewusst NICHT von selbst wieder an.
      # Nummer über stdin statt als Argument (sonst in `ps` sichtbar), Ausgaben verwerfen
      # (sonst steht sie im Journal).
      login_if_needed() {
        mullvad account get 2>/dev/null | grep -q "Not logged in on any account" || return 0
        for _ in $(seq 10); do # beim Booten ist das Netz evtl. noch nicht da
          if mullvad account login < ${config.sops.secrets."mullvad/account".path} >/dev/null 2>&1; then
            echo "Mullvad: angemeldet"
            return 0
          fi
          sleep 3
        done
        echo "Mullvad: Anmeldung fehlgeschlagen – Kontonummer in secrets.yaml prüfen (mullvad/account)" >&2
      }

      # Einzelne Fehler nur melden: Bräche das Skript ab, bliebe Mullvad unverbunden.
      setting() { mullvad "$@" || echo "Mullvad: '$*' fehlgeschlagen" >&2; }

      # Der Daemon nimmt erst ein paar Sekunden nach dem Start Befehle an
      for _ in $(seq 30); do
        if mullvad auto-connect set on; then
          setting lockdown-mode set on
          setting relay set multihop on
          setting relay set entry location de fra # Frankfurt
          setting relay set location any # Ausgang: beliebig
          login_if_needed
          mullvad connect || true # schlägt ohne gültige Anmeldung fehl – egal
          exit 0
        fi
        sleep 1
      done
      echo "Mullvad-Daemon nicht erreichbar" >&2
      exit 1
    '';
  };
}
