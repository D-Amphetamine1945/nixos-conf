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
    ./traces.nix
  ];

  home = {
    inherit username;
    homeDirectory = "/home/${username}";
    stateVersion = "26.11"; # nicht ändern, siehe system.stateVersion
  };

  programs.home-manager.enable = true;

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };
}
