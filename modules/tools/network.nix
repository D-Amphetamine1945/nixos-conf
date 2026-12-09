# Netzwerk-Tools: Diagnose, Mitschnitt, WireGuard-CLI
{ pkgs, ... }:
{
  programs.mtr.enable = true; # mtr (traceroute + ping)
  programs.bandwhich.enable = true; # Bandbreite pro Prozess

  # Wireshark, aber dein Benutzer ist bewusst NICHT in der Gruppe "wireshark": Die erlaubt
  # jedem Programm unter deinem Benutzer, über dumpcap allen Netzverkehr mitzuschneiden, auch
  # auf localhost (Docker, Entwicklungsserver) und im Mullvad-Tunnel vor der Verschlüsselung.
  # Mitschneiden deshalb mit sudo, angezeigt wird in Wireshark als dein Benutzer:
  #   sudo dumpcap -i <interface> -w - | wireshark -k -i -
  # Gespeicherte Mitschnitte (.pcapng) öffnet Wireshark wie gewohnt.
  programs.wireshark = {
    enable = true;
    package = pkgs.wireshark; # mit GUI
  };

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
