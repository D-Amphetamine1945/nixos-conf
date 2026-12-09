# Netzwerk: Rechnername, NetworkManager, MAC-Randomisierung, lokale Namen, Firewall
# (DNS: dns.nix, VPNs: ../vpn/, Netzwerk-Tools: ../tools/network.nix)
{ hostname, ... }:
{
  networking = {
    hostName = hostname;
    enableIPv6 = true; # Dual-Stack: IPv4 + IPv6
    networkmanager = {
      enable = true;

      # MAC-Randomisierung: Netze sehen nicht die echte Hardware-Adresse.
      # WLAN: bei jeder Verbindung eine neue Zufalls-MAC – kein Wiedererkennen über
      #   Netze und Besuche hinweg. (Soll das Heim-WLAN dich wiedererkennen, z. B. für
      #   eine feste IP: "stable" = pro Netz eine feste Zufalls-MAC.)
      # Kabel: "stable" – die FRITZ!Box sieht immer dasselbe Gerät (feste IP und
      #   Portfreigaben funktionieren), aber nie die echte MAC.
      wifi.macAddress = "random";
      ethernet.macAddress = "stable";
    };
    # Lokale Namen: DNS vom Router wird ignoriert (dns.nix), deshalb hier eintragen
    hosts = {
      "192.168.178.1" = [ "fritz.box" ]; # ANPASSEN, falls die FRITZ!Box eine andere IP hat
    };
    firewall.enable = true;
  };
}
