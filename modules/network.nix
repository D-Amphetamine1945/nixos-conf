# Netzwerk: NetworkManager, Cloudflare-DNS (IPv4 + IPv6), Mullvad, WireGuard, Netzwerk-Tools
{
  config,
  lib,
  pkgs,
  hostname,
  username,
  ...
}:
let
  # "#cloudflare-dns.com" = Servername für DNS-over-TLS
  cloudflare = [
    "1.1.1.1#cloudflare-dns.com"
    "1.0.0.1#cloudflare-dns.com"
    "2606:4700:4700::1111#cloudflare-dns.com"
    "2606:4700:4700::1001#cloudflare-dns.com"
  ];

  # ── company_vpn an Mullvad vorbei (Erklärung unten bei company_vpn) ──
  # Mullvads Ausnahme-Markierungen (aus dem Mullvad-Quellcode, talpid-core):
  mullvadBypassMark = "0x6d6f6c65"; # Paket-Mark: normale Route statt Mullvad-Tunnel
  mullvadSplitTunnelMark = "0x00000f41"; # Verbindungs-Mark: Mullvads Firewall lässt durch
  # Fester UDP-Port für die verschlüsselten Tunnelpakete. Unter 32768, damit ihn kein
  # zufällig gewählter Port (auch nicht der von Mullvad) belegt.
  companyVpnPort = 31820;
  companyVpnBypass = pkgs.writeText "company-vpn-bypass.nft" ''
    # Anlegen, löschen, neu anlegen: So ersetzt jeder Start die Regeln in einem Schritt.
    table inet company_vpn_bypass
    delete table inet company_vpn_bypass

    table inet company_vpn_bypass {
      chain output {
        # Läuft vor Mullvads Filter-Ketten (Priorität 0)
        type filter hook output priority mangle; policy accept;
        # Verschlüsselte Tunnelpakete (WireGuard sendet sie mit FwMark vom ListenPort)
        meta mark ${mullvadBypassMark} udp sport ${toString companyVpnPort} ct mark set ${mullvadSplitTunnelMark}
        # Verkehr in den Tunnel hinein (10.8.0.0/24, 10.11.0.0/24)
        oifname "company_vpn" ct mark set ${mullvadSplitTunnelMark}
      }
    }
  '';
in
{
  networking = {
    hostName = hostname;
    enableIPv6 = true; # Dual-Stack: IPv4 + IPv6
    networkmanager = {
      enable = true;
      # DNS vom Router/DHCP ignorieren – systemweit gilt nur Cloudflare (unten).
      # Lokale Namen deshalb über `hosts` eintragen.
      # (mkForce, weil das resolved-Modul hier sonst "systemd-resolved" setzt)
      dns = lib.mkForce "none";

      # MAC-Randomisierung: Netze sehen nicht die echte Hardware-Adresse.
      # WLAN: bei jeder Verbindung eine neue Zufalls-MAC – kein Wiedererkennen über
      #   Netze und Besuche hinweg. (Soll das Heim-WLAN dich wiedererkennen, z. B. für
      #   eine feste IP: "stable" = pro Netz eine feste Zufalls-MAC.)
      # Kabel: "stable" – die FRITZ!Box sieht immer dasselbe Gerät (feste IP und
      #   Portfreigaben funktionieren), aber nie die echte MAC.
      wifi.macAddress = "random";
      ethernet.macAddress = "stable";
    };
    hosts = {
      "192.168.178.1" = [ "fritz.box" ]; # ANPASSEN, falls die FRITZ!Box eine andere IP hat
    };
    firewall.enable = true;
  };

  # ── DNS: systemd-resolved mit Cloudflare ────────────────────────────
  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNS = cloudflare;
      FallbackDNS = cloudflare;
      # Nur verschlüsselt, mit Zertifikatsprüfung (cloudflare-dns.com).
      # "opportunistic" prüft kein Zertifikat und fällt still auf Klartext zurück –
      # ein Angreifer im selben Netz kann das erzwingen.
      # Kehrseite: In Netzen, die Port 853 blocken (manche Hotel-/Bahn-WLANs mit
      # Login-Seite), gibt es kein DNS. Dann Mullvad verbinden.
      DNSOverTLS = "true";
    };
  };

  # ── Mullvad VPN ─────────────────────────────────────────────────────
  # Bei aktiver Verbindung setzt Mullvad seinen eigenen DNS (kein Leak).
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

  # ── WireGuard: company_vpn ──────────────────────────────────────────
  # Nur 10.8.0.0/24 und 10.11.0.0/24 laufen durch den Tunnel, alles andere wie gehabt.
  #
  # Läuft NICHT durch Mullvad, sondern direkt über die normale Internetverbindung – der
  # Server sieht deine echte IP. Zwei Teile (Regeln: companyVpnBypass oben):
  #   Routing:  WireGuard markiert seine verschlüsselten Pakete mit Mullvads Ausnahme-Mark
  #             (FwMark) → sie nehmen die normale Route statt Mullvads Tunnel.
  #   Firewall: Mullvad blockt alles außerhalb seines Tunnels, außer Verbindungen mit der
  #             Split-Tunnel-Markierung (dieselbe wie bei `mullvad-exclude`). Die bekommen
  #             die Tunnelpakete und der Verkehr in den Tunnel – solange der Tunnel steht.
  # Klappt auch bei getrenntem Mullvad (Lockdown). Nur beim Verbinden braucht wg-quick DNS
  # für den Endpoint-Namen, dann muss Mullvad verbunden sein.
  # Voraussetzung: Mullvads Split-Tunneling läuft (siehe README → company_vpn).
  #
  # Gegenstelle (Public Key, Endpoint) und Schlüssel stehen nur verschlüsselt in
  # secrets/secrets.yaml → company_vpn/… Die .conf entsteht erst beim Aktivieren aus der
  # Vorlage unten, in /run/secrets/rendered/ (nur root) – nie im Nix-Store oder im Repo.
  #   sudo systemctl start wg-quick-company_vpn     verbinden   (stop = trennen)
  #   sudo wg show                                  Status, letzter Handshake
  # Secrets geändert? Nach dem rebuild: sudo systemctl restart wg-quick-company_vpn
  #
  # Bewusst ohne `DNS =` aus der Original-.conf: 1.1.1.1 ist systemweit schon eingestellt
  # (oben, verschlüsselt). wg-quick würde zusätzlich DNS-Server eintragen, neben Mullvads.
  sops.secrets = {
    "company_vpn/privateKey" = { };
    "company_vpn/presharedKey" = { };
    "company_vpn/publicKey" = { };
    "company_vpn/endpoint" = { };
  };
  sops.templates."company_vpn.conf".content = ''
    [Interface]
    PrivateKey = ${config.sops.placeholder."company_vpn/privateKey"}
    Address = 10.8.0.6/32, fdcc:ad94:bacf:61a4::cafe:6/128
    MTU = 1420
    ListenPort = ${toString companyVpnPort}
    FwMark = ${mullvadBypassMark}
    PreUp = ${pkgs.nftables}/bin/nft -f ${companyVpnBypass}
    PostDown = ${pkgs.nftables}/bin/nft delete table inet company_vpn_bypass

    [Peer]
    PublicKey = ${config.sops.placeholder."company_vpn/publicKey"}
    PresharedKey = ${config.sops.placeholder."company_vpn/presharedKey"}
    AllowedIPs = 10.11.0.0/24, 10.8.0.0/24
    Endpoint = ${config.sops.placeholder."company_vpn/endpoint"}
  '';

  networking.wg-quick.interfaces.company_vpn = {
    autostart = false; # true = beim Booten automatisch verbinden
    configFile = config.sops.templates."company_vpn.conf".path;
  };

  # ── Netzwerk-Tools ──────────────────────────────────────────────────
  programs.mtr.enable = true; # mtr (traceroute + ping)
  programs.bandwhich.enable = true; # Bandbreite pro Prozess
  programs.wireshark = {
    enable = true;
    package = pkgs.wireshark; # mit GUI
  };
  users.users.${username}.extraGroups = [ "wireshark" ];

  environment.systemPackages = with pkgs; [
    wireguard-tools # wg, wg-quick
    nmap
    whois
    dnsutils # dig, nslookup
    traceroute
    iperf3
    tcpdump
    ethtool
    socat
    netcat-openbsd
  ];
}
