# Netzwerk-Tools: Diagnose, Mitschnitt, WireGuard-CLI
{ pkgs, username, ... }:
{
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
