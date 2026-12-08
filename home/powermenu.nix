# Power-Menü als Fuzzel-Liste: Super+Escape oder Klick auf das Power-Symbol in der Waybar
{ pkgs, config, ... }:
let
  # Nerd-Font-Symbol aus Codepoint
  nf = code: builtins.fromJSON ''"\u${code}"'';
  fuzzel = "${config.programs.fuzzel.package}/bin/fuzzel";

  powermenu = pkgs.writeShellScriptBin "powermenu" ''
    choice=$(printf '%s\n' \
      "${nf "f023"}  Sperren" \
      "${nf "f08b"}  Abmelden" \
      "${nf "f186"}  Bereitschaft" \
      "${nf "f021"}  Neustart" \
      "${nf "f011"}  Herunterfahren" \
      | ${fuzzel} --dmenu --prompt "${nf "f011"}  " --lines 5 --width 24)

    case "$choice" in
      *Sperren)        loginctl lock-session ;;
      *Abmelden)       hyprctl dispatch 'hl.dsp.exit()' ;;
      *Bereitschaft)   systemctl suspend ;; # hypridle sperrt vorher den Bildschirm
      *Neustart)       systemctl reboot ;;
      *Herunterfahren) systemctl poweroff ;;
    esac
  '';
in
{
  home.packages = [ powermenu ];
}
