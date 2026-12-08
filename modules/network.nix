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

  # Automatisch verbinden: Der Tunnel steht schon beim Booten, noch vor dem Login.
  # Der Schalter liegt in Mullvads eigenen Einstellungen; dieser Dienst schaltet ihn
  # bei jedem Start ein, damit er nicht versehentlich aus bleibt.
  # Wirkt erst, wenn die Kontonummer eingetragen ist (README → Einmalig von Hand).
  systemd.services.mullvad-autoconnect = {
    description = "Mullvad: automatisch verbinden";
    wantedBy = [ "multi-user.target" ];
    after = [ "mullvad-daemon.service" ];
    requires = [ "mullvad-daemon.service" ];
    path = [ config.services.mullvad-vpn.package ];
    serviceConfig.Type = "oneshot";
    script = ''
      # Der Daemon nimmt erst ein paar Sekunden nach dem Start Befehle an
      for _ in $(seq 30); do
        if mullvad auto-connect set on; then
          mullvad connect || true # schlägt ohne Kontonummer fehl – egal
          exit 0
        fi
        sleep 1
      done
      echo "Mullvad-Daemon nicht erreichbar" >&2
      exit 1
    '';
  };

  # ── WireGuard ───────────────────────────────────────────────────────
  # Schnellster Weg für eigene Tunnel:  nmcli connection import type wireguard file wg0.conf
  # Deklarativ (privater Schlüssel per sops, siehe secrets/README.md):
  #
  # sops.secrets."wireguard/wg0" = { };
  # networking.wg-quick.interfaces.wg0 = {
  #   address = [ "10.0.0.2/24" "fd00::2/64" ];
  #   privateKeyFile = config.sops.secrets."wireguard/wg0".path;
  #   autostart = false;                       # starten: systemctl start wg-quick-wg0
  #   peers = [{
  #     publicKey = "SERVER_PUBLIC_KEY";
  #     endpoint = "vpn.example.com:51820";
  #     allowedIPs = [ "10.0.0.0/24" "fd00::/64" ];
  #     persistentKeepalive = 25;
  #   }];
  # };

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
