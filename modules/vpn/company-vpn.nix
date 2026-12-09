# WireGuard: company_vpn – an Mullvad vorbei. README → company_vpn
# Nur 10.8.0.0/24 und 10.11.0.0/24 laufen durch den Tunnel, alles andere wie gehabt.
#
# Läuft NICHT durch Mullvad, sondern direkt über die normale Internetverbindung – der
# Server sieht deine echte IP. Zwei Teile (Regeln: companyVpnBypass unten):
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
# (../network/dns.nix, verschlüsselt). wg-quick würde zusätzlich DNS-Server eintragen,
# neben Mullvads.
{ config, pkgs, ... }:
let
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
}
