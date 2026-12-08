# Farbschema "Gogh"
# Quelle: https://github.com/Gogh-Co/Gogh/blob/master/themes/Gogh.yml
#
# Zentrale Palette für das ganze System. Alle Module lesen ihre Farben von hier.
# Hex-Werte OHNE "#", damit jedes Programm sein eigenes Format bauen kann.
rec {
  name = "Gogh";

  background = "0D1926";
  foreground = "ECF0F1";
  cursor = "ECF0F1";

  normal = {
    black = "243342";
    red = "C54133";
    green = "27AE60";
    yellow = "EDB20A";
    blue = "2479D0";
    magenta = "7D3EA0";
    cyan = "1D8579";
    white = "C9CCCD";
  };

  bright = {
    black = "34495E";
    red = "E74C3C";
    green = "2ECC71";
    yellow = "F1C40F";
    blue = "3498DB";
    magenta = "9B59B6";
    cyan = "2AA198";
    white = "ECF0F1";
  };

  # ANSI-Reihenfolge 0–15 (Terminal, TTY, VS-Code-Terminal …)
  ansi = [
    normal.black
    normal.red
    normal.green
    normal.yellow
    normal.blue
    normal.magenta
    normal.cyan
    normal.white
    bright.black
    bright.red
    bright.green
    bright.yellow
    bright.blue
    bright.magenta
    bright.cyan
    bright.white
  ];

  # UI-Rollen
  surface = normal.black; # Panels, Kopfleisten, Eingabefelder
  overlay = bright.black; # Rahmen, Auswahl, Trennlinien
  muted = normal.white; # Sekundärtext
  accent = bright.blue; # Fokus, aktive Elemente
  accentAlt = bright.cyan; # zweite Akzentfarbe (Verläufe)
  urgent = bright.red;
  warning = bright.yellow;
  success = bright.green;
}
