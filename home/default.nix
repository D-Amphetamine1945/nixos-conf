# Benutzer-Konfiguration (Home Manager)
{ username, ... }:
{
  imports = [
    ./hyprland
    ./waybar.nix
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
}
