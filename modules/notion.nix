# Notion als eigenes App-Fenster
#
# Es gibt keine offizielle Notion-App für Linux. Deshalb läuft notion.so hier in
# ungoogled-chromium als App-Fenster (ohne Tabs/Adressleiste) mit eigenem Profil
# in ~/.local/share/notion-app.
#   - Nicht in Brave: Brave löscht per Richtlinie beim Beenden alle Cookies,
#     du müsstest dich bei Notion jedes Mal neu anmelden.
#   - Nicht notion-app-enhanced aus nixpkgs: inoffizieller Build von 2021 mit
#     veraltetem Electron (ungepatchte Sicherheitslücken).
# Starten: Fuzzel → "Notion", oder `notion` im Terminal.
# Schalter: my.notion.enable (modules/features.nix)
{
  config,
  lib,
  pkgs,
  ...
}:
let
  notion = pkgs.writeShellScriptBin "notion" ''
    exec ${pkgs.ungoogled-chromium}/bin/chromium \
      --user-data-dir="''${XDG_DATA_HOME:-$HOME/.local/share}/notion-app" \
      --app=https://www.notion.so \
      --password-store=gnome-libsecret \
      "$@"
  '';

  desktopItem = pkgs.makeDesktopItem {
    name = "notion";
    desktopName = "Notion";
    comment = "Notizen, Wiki & Projekte (Web-App)";
    exec = "notion";
    icon = "notion"; # aus dem Papirus-Icon-Theme
    categories = [ "Office" ];
  };
in
lib.mkIf config.my.notion.enable {
  environment.systemPackages = [
    notion
    desktopItem
  ];

  # Richtlinien für Chromium. Sonst nutzt nichts auf dem System Chromium,
  # sie gelten also praktisch nur für das Notion-Fenster (prüfen: chrome://policy).
  # Cookies bleiben erhalten – das ist der Sinn des eigenen Profils.
  environment.etc."chromium/policies/managed/notion.json".text = builtins.toJSON {
    PasswordManagerEnabled = false; # Passwörter in KeePassXC/Bitwarden
    AutofillAddressEnabled = false;
    AutofillCreditCardEnabled = false;
    BlockThirdPartyCookies = true;
    WebRtcIPHandling = "disable_non_proxied_udp"; # echte IP nicht an WebRTC verraten
    SearchSuggestEnabled = false;
    BackgroundModeEnabled = false; # Fenster zu = Chromium beendet
    DefaultBrowserSettingEnabled = false; # nicht fragen, ob Standardbrowser
    PromotionalTabsEnabled = false;
    MetricsReportingEnabled = false;
  };
}
