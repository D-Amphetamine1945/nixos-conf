# Farbschema "Rosé Pine" (Hauptvariante)
# Quelle: https://rosepinetheme.com/palette/
#
# Zentrale Palette für das ganze System. Alle Module lesen ihre Farben von hier.
# Hex-Werte OHNE "#", damit jedes Programm sein eigenes Format bauen kann.
let
  # Die Farben unter ihren Rosé-Pine-Namen. Programme nutzen die Rollen weiter unten.
  rp = {
    base = "191724";
    surface = "1f1d2e";
    overlay = "26233a";
    muted = "6e6a86";
    subtle = "908caa";
    text = "e0def4";
    love = "eb6f92";
    gold = "f6c177";
    rose = "ebbcba";
    pine = "31748f";
    foam = "9ccfd8";
    iris = "c4a7e7";
    highlightMed = "403d52";
    highlightHigh = "524f67";
  };
in
rec {
  name = "Rose Pine";
  slug = "rose-pine"; # Name der Themes in Ghostty, btop, Starship, Plymouth …

  background = rp.base;
  foreground = rp.text;
  cursor = rp.text;

  # 16 Terminalfarben wie im offiziellen Rosé-Pine-Terminal-Theme
  normal = {
    black = rp.overlay;
    red = rp.love;
    green = rp.pine;
    yellow = rp.gold;
    blue = rp.foam;
    magenta = rp.iris;
    cyan = rp.rose;
    white = rp.text;
  };

  bright = normal // {
    black = rp.muted;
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
  surface = rp.overlay; # Panels, Kopfleisten, Eingabefelder, aktuelle Zeile
  overlay = rp.highlightHigh; # Rahmen, Auswahl, Trennlinien
  dim = rp.muted; # gedimmter Text: Kommentare, Vorschläge, Inaktives
  muted = rp.subtle; # Sekundärtext
  accent = rp.iris; # Fokus, aktive Elemente; Text darauf in `background`
  accentAlt = rp.rose; # zweite Akzentfarbe (Verläufe)
  deep = rp.pine; # dunkler Akzent für Flächen (Fortschrittsbalken, Avatare)
  urgent = rp.love;
  warning = rp.gold;
  success = rp.foam;
}
