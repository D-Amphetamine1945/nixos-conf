# VS Code mit Rosé-Pine-Farben
#
# Hinweis: Weil die settings.json von Nix verwaltet wird, ist sie schreibgeschützt.
# Einstellungen also hier ändern (oder den userSettings-Block entfernen).
# Schalter: my.vscode.enable (modules/features.nix)
{
  lib,
  osConfig,
  palette,
  ...
}:
let
  c = palette;
  h = hex: "#${hex}";

  ansiNames = [
    "Black"
    "Red"
    "Green"
    "Yellow"
    "Blue"
    "Magenta"
    "Cyan"
    "White"
  ];
  terminalColors = lib.listToAttrs (
    lib.imap0 (
      i: hex:
      let
        base = builtins.elemAt ansiNames (lib.mod i 8);
      in
      lib.nameValuePair "terminal.ansi${lib.optionalString (i >= 8) "Bright"}${base}" (h hex)
    ) c.ansi
  );
in
{
  programs.vscode = {
    enable = osConfig.my.vscode.enable;
    profiles.default.userSettings = {
      "workbench.colorTheme" = "Default Dark Modern";
      "window.titleBarStyle" = "custom";
      "editor.fontFamily" = "'JetBrainsMono Nerd Font', monospace";
      "editor.fontLigatures" = true;
      "editor.fontSize" = 14;
      "terminal.integrated.fontFamily" = "JetBrainsMono Nerd Font";
      "telemetry.telemetryLevel" = "off";
      "update.mode" = "none"; # Updates kommen über Nix
      # Keine Kopien deiner Dateien in ~/.config/Code: weder jede gespeicherte Version
      # (Local History) noch ungespeicherte Änderungen beim Schließen (Hot Exit – VS Code
      # fragt dann stattdessen, ob du speichern willst).
      "workbench.localHistory.enabled" = false;
      "files.hotExit" = "off";

      "workbench.colorCustomizations" = {
        "focusBorder" = h c.accent;
        "foreground" = h c.foreground;
        "editor.background" = h c.background;
        "editor.foreground" = h c.foreground;
        "editor.lineHighlightBackground" = h c.surface;
        "editor.selectionBackground" = h c.overlay;
        "editorCursor.foreground" = h c.cursor;
        "editorLineNumber.foreground" = h c.dim;
        "editorLineNumber.activeForeground" = h c.muted;
        "editorGroupHeader.tabsBackground" = h c.background;
        "tab.activeBackground" = h c.surface;
        "tab.inactiveBackground" = h c.background;
        "tab.activeBorderTop" = h c.accent;
        "sideBar.background" = h c.background;
        "sideBarSectionHeader.background" = h c.surface;
        "activityBar.background" = h c.background;
        "activityBar.foreground" = h c.accent;
        "activityBarBadge.background" = h c.accent;
        "activityBarBadge.foreground" = h c.background;
        "titleBar.activeBackground" = h c.background;
        "titleBar.inactiveBackground" = h c.background;
        "statusBar.background" = h c.surface;
        "statusBar.foreground" = h c.foreground;
        "panel.background" = h c.background;
        "list.activeSelectionBackground" = h c.surface;
        "list.hoverBackground" = h c.surface;
        "button.background" = h c.accent;
        "button.foreground" = h c.background;
        "input.background" = h c.surface;
        "dropdown.background" = h c.surface;
        "terminal.background" = h c.background;
        "terminal.foreground" = h c.foreground;
        "terminalCursor.foreground" = h c.cursor;
      }
      // terminalColors;
    };
  };
}
