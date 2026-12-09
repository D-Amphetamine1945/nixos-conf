# Einstellungen zum Klicken: Super + I (oder „Einstellungen“ in Fuzzel) öffnet eine Liste mit
# den grafischen Einstellungs-Programmen. Dazu das Netzwerk-Symbol im Tray der Waybar
# (WLAN wählen, Verbindungen, VPN).
#
# Was hier per Klick geändert wird, bleibt erhalten. Alles andere (Farben, Tastenkürzel,
# Programme) steht in dieser Config und gilt nach `rebuild`.
{ pkgs, config, ... }:
let
  nf = code: builtins.fromJSON ''"\u${code}"'';
  fuzzel = "${config.programs.fuzzel.package}/bin/fuzzel";

  einstellungen = pkgs.writeShellScriptBin "einstellungen" ''
    choice=$(printf '%s\n' \
      "${nf "f108"}  Bildschirme" \
      "${nf "f028"}  Ton" \
      "${nf "f1eb"}  Netzwerk & WLAN" \
      "${nf "f132"}  VPN (Mullvad)" \
      | ${fuzzel} --dmenu --prompt "${nf "f013"}  " --lines 4 --width 26)

    case "$choice" in
      # Auflösung, Bildrate, Anordnung, Skalierung. Speichert nach ~/.config/hypr/monitors.lua,
      # das hyprland.lua nach den Standardwerten einliest; danach neu laden, damit es gilt.
      *Bildschirme) ${pkgs.nwg-displays}/bin/nwg-displays && hyprctl reload ;;
      *Ton)         exec ${pkgs.pwvucontrol}/bin/pwvucontrol ;;
      *Netzwerk*)   exec ${pkgs.networkmanagerapplet}/bin/nm-connection-editor ;;
      *VPN*)        exec mullvad-vpn ;;
    esac
  '';
in
{
  home.packages = [
    einstellungen
    pkgs.nwg-displays
    pkgs.networkmanagerapplet # nm-connection-editor (auch Klick aufs Netzwerk in der Waybar)
  ];

  xdg.desktopEntries.einstellungen = {
    name = "Einstellungen";
    comment = "Bildschirme, Ton, Netzwerk, VPN";
    exec = "einstellungen";
    icon = "preferences-system";
    categories = [ "Settings" ];
  };

  # Netzwerk-Symbol im Tray: WLAN wählen, Verbindungen bearbeiten
  services.network-manager-applet.enable = true;
  # Startet nm-applet mit --indicator. Ohne das nutzt es das alte X11-Tray-Protokoll, und
  # das Symbol fehlt in der Waybar.
  xsession.preferStatusNotifierItems = true;
}
