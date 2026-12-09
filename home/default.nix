# Benutzer-Konfiguration (Home Manager)
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # Favoriten in der Seitenleiste von PCManFM (und in GTK-Dateidialogen), in dieser Reihenfolge.
  # Fehlende Ordner werden angelegt.
  favorites = map (d: "${config.home.homeDirectory}/${d}") [
    "Downloads"
    "Pictures"
    "Videos"
    "Documents"
    "Projects"
    "VirtualMachines"
  ];

  # Ergänzt die GTK-Lesezeichen nur, statt die Datei zu ersetzen: Was du in PCManFM per Klick
  # hinzufügst, bleibt erhalten. Ein entferntes Favorit kommt beim nächsten `rebuild` wieder.
  ensureFavorites = pkgs.writeShellScript "ensure-favorites" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
      ]
    }
    f=${config.xdg.configHome}/gtk-3.0/bookmarks
    mkdir -p ${lib.escapeShellArgs favorites} "$(dirname "$f")"
    touch "$f"
    for d in ${lib.escapeShellArgs favorites}; do
      grep -q "^file://$d\( \|$\)" "$f" || echo "file://$d" >> "$f"
    done
  '';
in
{
  imports = [
    ./hyprland
    ./waybar.nix
    ./kontrollzentrum
    ./desktop-tools.nix
    ./theme.nix
    ./terminal.nix
    ./git.nix
    ./gpg.nix
    ./dev.nix
    ./brave.nix
    ./vscode.nix
    ./element.nix
    ./editor.nix
    ./powermenu.nix
    ./settings.nix
    ./traces.nix
  ];

  home = {
    inherit username;
    homeDirectory = "/home/${username}";
    stateVersion = "26.11"; # nicht ändern, siehe system.stateVersion
  };

  programs.home-manager.enable = true;

  # Keine Manpage aller Home-Manager-Optionen (`man home-configuration.nix`): Sie wird lokal
  # gebaut und ließ den Rebuild scheitern. Die Optionen stehen auch online:
  # https://nix-community.github.io/home-manager/options.xhtml
  manual.manpages.enable = false;

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };

  # Favoriten (oben): nach den Standardordnern anlegen und als Lesezeichen eintragen
  home.activation.fileManagerFavorites = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${ensureFavorites}
  '';
}
