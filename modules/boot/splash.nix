# Passwortabfrage beim Booten: grafisch (Plymouth) statt einer Textzeile zwischen den
# Kernel-Meldungen. Eigenes Theme in Rosé-Pine-Farben im Stil des Sperrbildschirms (hyprlock):
# Hintergrundbild (theme/wallpapers.nix), NixOS-Logo, abgerundetes Eingabefeld mit
# Akzentrahmen, ein Punkt pro Zeichen, Symbol bei gedrückter Feststelltaste. Esc schaltet
# zwischen Bild und Boot-Meldungen um.
# Ausschalten und Probleme: README → Passwortabfrage beim Booten
{
  config,
  lib,
  pkgs,
  palette,
  ...
}:
let
  cfg = config.my.bootSplash;
  c = palette;
  im = color: "'#${color}'"; # Farbe für ImageMagick
  ply = color: "0x${lib.toLower color}"; # Farbe für Plymouth
  wallpapers = pkgs.callPackage ../../theme/wallpapers.nix { };

  # Schrift des Sperrbildschirms. Im initrd liegt nur diese eine Schriftdatei.
  font = pkgs.runCommand "plymouth-font" { } ''
    src=$(find ${pkgs.nerd-fonts.jetbrains-mono}/share/fonts -name JetBrainsMonoNerdFont-Regular.ttf -print -quit)
    [ -n "$src" ] || { echo "JetBrainsMonoNerdFont-Regular.ttf nicht gefunden" >&2; exit 1; }
    mkdir -p $out
    cp "$src" $out/JetBrainsMonoNerdFont-Regular.ttf
  '';

  # Aufbau wie das Standard-Theme "spinner" (Plugin two-step), mit eigenen Bildern. Maße des
  # Eingabefelds wie bei hyprlock (home/hyprland/default.nix).
  theme = pkgs.runCommand "plymouth-theme-${c.slug}" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    dir=$out/share/plymouth/themes/${c.slug}
    mkdir -p $dir
    spinner=${config.boot.plymouth.package}/share/plymouth/themes/spinner

    # Aus "spinner", umgefärbt: Ladekreis bis zur Abfrage (throbber), seine Ausblend-Animation
    # (animation, ohne sie lässt Plymouth den Ladekreis weg) und das Feststelltasten-Symbol
    for f in $spinner/throbber-*.png $spinner/animation-*.png; do
      magick "$f" -colorspace sRGB -fill ${im c.accent} -colorize 100 PNG32:"$dir/$(basename "$f")"
    done
    magick $spinner/capslock.png -colorspace sRGB -fill ${im c.warning} -colorize 100 \
      PNG32:$dir/capslock.png

    # Hintergrundbild (theme/wallpapers.nix → boot). Liegt in der initrd, deshalb auf 1920×1080
    # verkleinert; Plymouth skaliert es auf den Bildschirm (ScaleBackgroundImage). Leicht
    # abgedunkelt, damit Logo und Eingabefeld davor gut lesbar bleiben.
    magick ${wallpapers.boot}'[0]' -colorspace sRGB -resize '1920x1080^' -gravity center \
      -extent 1920x1080 -fill ${im c.background} -colorize 35 PNG24:$dir/background.png

    # NixOS-Logo über dem Feld
    magick ${pkgs.nixos-icons}/share/icons/hicolor/128x128/apps/nix-snowflake-white.png \
      -colorspace sRGB -fill ${im c.accent} -colorize 100 PNG32:$dir/watermark.png

    # Eingabefeld: 320×50, rund, 2 px Rahmen
    magick -size 320x50 xc:none -fill ${im c.surface} -stroke ${im c.accent} -strokewidth 2 \
      -draw 'roundrectangle 1,1 318,48 24,24' PNG32:$dir/entry.png

    # Ein Punkt pro Zeichen. Plymouth reiht die Bilder aneinander, der Rand ist der Abstand.
    magick -size 24x24 xc:none -fill ${im c.foreground} \
      -draw 'circle 11.5,11.5 11.5,5.5' PNG32:$dir/bullet.png

    # Schloss links neben dem Feld (Bügel, Körper, Schlüsselloch), rechts davon etwas Abstand
    magick -size 36x50 xc:none \
      -fill none -stroke ${im c.accent} -strokewidth 3 -draw 'arc 7,11 21,33 180,360' \
      -stroke none -fill ${im c.accent} -draw 'roundrectangle 3,22 25,40 3,3' \
      -fill ${im c.surface} -draw 'circle 14,30 14,32.5' \
      PNG32:$dir/lock.png

    # Bewusst ohne keyboard.png: Plymouth würde neben dem Feld den Namen der Tastaturbelegung
    # anzeigen, unter NixOS ist das ein /nix/store-Pfad.

    cat > $dir/${c.slug}.plymouth <<EOF
    [Plymouth Theme]
    Name=${c.name}
    Description=Passwortabfrage in ${c.name}-Farben (modules/boot/splash.nix)
    ModuleName=two-step

    [two-step]
    ImageDir=$dir
    Font=JetBrainsMono Nerd Font 12
    TitleFont=JetBrainsMono Nerd Font 24
    MonospaceFont=JetBrainsMono Nerd Font 10
    WatermarkHorizontalAlignment=.5
    WatermarkVerticalAlignment=.38
    DialogHorizontalAlignment=.5
    DialogVerticalAlignment=.55
    HorizontalAlignment=.5
    VerticalAlignment=.55
    TitleHorizontalAlignment=.5
    TitleVerticalAlignment=.382
    Transition=none
    TransitionDuration=0.0
    ScaleBackgroundImage=true
    BackgroundStartColor=${ply c.background}
    BackgroundEndColor=${ply c.background}
    ConsoleLogBackgroundColor=${ply c.background}
    ProgressBarBackgroundColor=${ply c.surface}
    ProgressBarForegroundColor=${ply c.accent}
    MessageBelowAnimation=true

    [boot-up]
    UseEndAnimation=false

    [shutdown]
    UseEndAnimation=false

    [reboot]
    UseEndAnimation=false
    EOF
  '';
in
{
  options.my.bootSplash.enable = lib.mkEnableOption "grafische Passwortabfrage beim Booten (Plymouth)" // {
    default = true;
  };

  config = lib.mkIf cfg.enable {
    boot.plymouth = {
      enable = true;
      theme = c.slug;
      themePackages = [ theme ];
      font = "${font}/JetBrainsMonoNerdFont-Regular.ttf";
    };

    # ── Ruhiger Start ───────────────────────────────────────────────────
    # Nur Fehler auf den Bildschirm, damit keine Kernel- und udev-Meldungen über die Abfrage
    # laufen. Im Journal (journalctl -b) steht weiterhin alles.
    boot.consoleLogLevel = 3;
    boot.kernelParams = [
      "quiet"
      "udev.log_level=3"
      # Tastatur über die Konsole lesen: Dann gilt dieselbe deutsche Belegung wie bisher bei
      # der Textabfrage. Ohne diesen Schalter liest Plymouth die Tastatur selbst und nimmt das
      # US-Layout, sobald es im initrd die xkb-Daten findet (ein Layout ist dort nicht
      # eingetragen). Das Passwort käme dann falsch an (y/z, Umlaute, Sonderzeichen).
      "plymouth.use-legacy-input"
    ];

    # ── Kein Plymouth beim Herunterfahren ───────────────────────────────
    # Für den Ausschalt-Bildschirm startet Plymouth einen Prozess von der Systemplatte, der bis
    # zum Schluss weiterläuft. Hält er dabei Dateien der Platte offen, lässt sie sich nicht
    # aushängen, das LUKS-Gerät bleibt offen und der Schlüssel im RAM
    # (../hardening/luks-wipe.nix). Ausgeschlossen ist das nicht, deshalb läuft Plymouth nur
    # beim Booten. Beim Ausschalten sieht der Bildschirm aus wie bisher.
    systemd.services =
      lib.genAttrs
        [
          "plymouth-halt"
          "plymouth-kexec"
          "plymouth-poweroff"
          "plymouth-reboot"
          "plymouth-switch-root-initramfs"
        ]
        (_: {
          enable = false;
          wantedBy = lib.mkForce [ ];
        });
  };
}
