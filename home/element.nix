# Element: eigenes Theme "Rose Pine" (Element ergänzt damit seine mitgelieferte config.json)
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
    default_theme = "custom-${c.name}";
    setting_defaults = {
      feature_custom_themes = true;
      custom_themes = [
        {
          inherit (c) name;
          is_dark = true;
          colors = {
            accent-color = h c.accent;
            primary-color = h c.accent;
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
              c.accent
              c.accentAlt
              c.success
              c.warning
              c.urgent
              c.muted
            ];
            # Weiße Initialen darauf, deshalb dunkle Töne
            avatar-background-colors = map h [
              c.deep
              c.overlay
              c.dim
            ];
          };
        }
      ];
    };
  };
}
