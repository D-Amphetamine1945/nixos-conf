# Gaming: Steam + Proton-GE, GameMode, Gamescope, MangoHud
{ pkgs, ... }:
{
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true; # Startoption in Steam: gamemoderun %command%
  programs.gamescope.enable = true;

  environment.systemPackages = [ pkgs.mangohud ]; # Startoption: mangohud %command%
}
