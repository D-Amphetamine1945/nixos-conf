# Systemweites Aussehen: GTK, Qt, Cursor, Icons – alles in Rosé-Pine-Farben
{ lib, pkgs, palette, ... }:
let
  c = palette;

  # ── GTK: libadwaita-/adw-gtk3-Farbvariablen ─────────────────────────
  # Akzentflächen (Knöpfe, Schalter, Auswahl) sind hell, Text darauf deshalb dunkel
  gtkColors = {
    accent_color = c.accent;
    accent_bg_color = c.accent;
    accent_fg_color = c.background;
    destructive_color = c.urgent;
    destructive_bg_color = c.urgent;
    destructive_fg_color = c.background;
    success_color = c.success;
    warning_color = c.warning;
    error_color = c.urgent;
    window_bg_color = c.background;
    window_fg_color = c.foreground;
    view_bg_color = c.background;
    view_fg_color = c.foreground;
    headerbar_bg_color = c.surface;
    headerbar_fg_color = c.foreground;
    headerbar_backdrop_color = c.background;
    sidebar_bg_color = c.surface;
    sidebar_fg_color = c.foreground;
    card_bg_color = c.surface;
    card_fg_color = c.foreground;
    dialog_bg_color = c.surface;
    dialog_fg_color = c.foreground;
    popover_bg_color = c.surface;
    popover_fg_color = c.foreground;
  };

  # GTK 3 + ältere libadwaita: @define-color
  defineColors = lib.concatStrings (
    lib.mapAttrsToList (name: hex: "@define-color ${name} #${hex};\n") gtkColors
  );

  # libadwaita >= 1.6: CSS-Variablen
  cssVars =
    ":root {\n"
    + lib.concatStrings (
      lib.mapAttrsToList (
        name: hex: "  --${lib.replaceStrings [ "_" ] [ "-" ] name}: #${hex};\n"
      ) gtkColors
    )
    + "}\n";

  # ── Qt: Farbschema für qt5ct/qt6ct ──────────────────────────────────
  # Reihenfolge = QPalette-Rollen: WindowText, Button, Light, Midlight, Dark,
  # Mid, Text, BrightText, ButtonText, Base, Window, Shadow, Highlight,
  # HighlightedText, Link, LinkVisited, AlternateBase, NoRole, ToolTipBase,
  # ToolTipText, PlaceholderText
  qtRoles =
    text:
    map (hex: "#ff${lib.toLower hex}") [
      text
      c.surface
      c.overlay
      c.overlay
      c.background
      c.surface
      text
      c.foreground
      text
      c.background
      c.surface
      "000000"
      c.accent
      c.background
      c.accent
      c.accentAlt
      c.surface
      c.background
      c.surface
      c.foreground
      c.muted
    ];
  qtLine = text: lib.concatStringsSep ", " (qtRoles text);

  qtColors = pkgs.writeText "${c.slug}-qt-colors.conf" ''
    [ColorScheme]
    active_colors=${qtLine c.foreground}
    disabled_colors=${qtLine c.dim}
    inactive_colors=${qtLine c.foreground}
  '';

  qtctSettings = {
    Appearance = {
      style = "Fusion";
      custom_palette = true;
      color_scheme_path = "${qtColors}";
      icon_theme = "Papirus-Dark";
      standard_dialogs = "xdgdesktopportal";
    };
    Fonts = {
      general = ''"Noto Sans,11"'';
      fixed = ''"JetBrainsMono Nerd Font,11"'';
    };
  };
in
{
  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    font = {
      name = "Noto Sans";
      size = 11;
    };
    gtk3.extraCss = defineColors;
    gtk4.extraCss = defineColors + cssVars;
  };

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    qt5ctSettings = qtctSettings;
    qt6ctSettings = qtctSettings;
  };
}
