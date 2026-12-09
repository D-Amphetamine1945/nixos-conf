# Gaming: Steam + Proton-GE, GameMode, Gamescope, MangoHud
# Schalter: my.gaming.enable (modules/features.nix)
{
  config,
  lib,
  pkgs,
  ...
}:
lib.mkIf config.my.gaming.enable {
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true; # Startoption in Steam: gamemoderun %command%
  programs.gamescope.enable = true;

  # 32-Bit-Grafiktreiber für Steam und Proton (eine zweite Kopie von Mesa/LLVM)
  hardware.graphics.enable32Bit = true;

  environment.systemPackages = [ pkgs.mangohud ]; # Startoption: mangohud %command%
}
