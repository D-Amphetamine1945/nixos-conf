# DNS: systemd-resolved mit Cloudflare (IPv4 + IPv6), nur verschlüsselt (DNS-over-TLS)
# Ist Mullvad verbunden, setzt Mullvad seinen eigenen DNS (kein Leak). README → DNS
{ lib, ... }:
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
  # DNS vom Router/DHCP ignorieren – systemweit gilt nur Cloudflare (unten).
  # Lokale Namen deshalb über `networking.hosts` eintragen (base.nix).
  # (mkForce, weil das resolved-Modul hier sonst "systemd-resolved" setzt)
  networking.networkmanager.dns = lib.mkForce "none";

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
}
