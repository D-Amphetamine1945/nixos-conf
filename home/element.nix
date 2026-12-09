# Element: eigenes Theme "Gogh" (Element ergänzt damit seine mitgelieferte config.json)
# Schalter: my.element.enable (modules/features.nix)
{
  lib,
  osConfig,
  palette,
  ...
}:
let
  c = palette;
  h = hex: "#${hex}";
in
lib.mkIf osConfig.my.element.enable {
  xdg.configFile."Element/config.json".text = builtins.toJSON {
    default_theme = "custom-Gogh";
    setting_defaults = {
      feature_custom_themes = true;
      custom_themes = [
        {
          name = "Gogh";
          is_dark = true;
          colors = {
            accent-color = h c.accent;
            primary-color = h c.normal.blue;
            warning-color = h c.urgent;
            sidebar-color = h c.background;
            roomlist-background-color = h c.background;
            roomlist-text-color = h c.foreground;
            roomlist-text-secondary-color = h c.muted;
            roomlist-highlights-color = h c.surface;
            roomlist-separator-color = h c.overlay;
            timeline-background-color = h c.background;
            timeline-text-color = h c.foreground;
            timeline-text-secondary-color = h c.muted;
            timeline-highlights-color = h c.surface;
            username-colors = map h [
              c.bright.blue
              c.bright.magenta
              c.bright.green
              c.bright.yellow
              c.bright.cyan
              c.bright.red
              c.normal.blue
              c.normal.magenta
            ];
            avatar-background-colors = map h [
              c.normal.blue
              c.normal.magenta
              c.normal.green
            ];
          };
        }
      ];
    };
  };
}
