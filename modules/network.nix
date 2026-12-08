# Netzwerk: NetworkManager, Cloudflare-DNS (IPv4 + IPv6), Mullvad, WireGuard, Netzwerk-Tools
{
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
      dns = "none";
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
      # Verschlüsselt, wenn möglich. "true" = nur verschlüsselt (strenger,
      # aber kein DNS mehr in Netzen, die Port 853 blockieren).
      DNSOverTLS = "opportunistic";
    };
  };

  # ── Mullvad VPN ─────────────────────────────────────────────────────
  # Bei aktiver Verbindung setzt Mullvad seinen eigenen DNS (kein Leak).
  services.mullvad-vpn = {
    enable = true; # Daemon + CLI (`mullvad`)
    gui.enable = true; # Desktop-App (`mullvad-vpn`)
  };

  # ── WireGuard ───────────────────────────────────────────────────────
  # Schnellster Weg für eigene Tunnel:  nmcli connection import type wireguard file wg0.conf
  # Deklarativ (privater Schlüssel per sops, siehe secrets/README.md;
  # dafür `config` oben zu den Modul-Argumenten hinzufügen):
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
