# Desktop-Helfer: Launcher, Benachrichtigungen, Polkit,
# Dateimanager, Archive, Bild- und PDF-Betrachter, Standard-Apps
{ pkgs, palette, ... }:
let
  c = palette;
  h = hex: "#${hex}";

  # Standard-Apps pro Dateityp (Doppelklick in PCManFM, Links usw.)
  defaultsFor = app: types: builtins.listToAttrs (map (t: { name = t; value = app; }) types);
in
{
  home.packages = with pkgs; [
    pcmanfm # Dateimanager
    xarchiver # Archive (PCManFM: Rechtsklick → Entpacken/Komprimieren)
    unrar # RAR-Unterstützung für xarchiver
    pwvucontrol # Lautstärke-Mixer
    grim # Screenshots
    slurp # Bereichsauswahl
    wl-clipboard # wl-copy / wl-paste
    playerctl # Medientasten
    libnotify # notify-send
  ];

  # ── Bildbetrachter ──────────────────────────────────────────────────
  programs.imv = {
    enable = true;
    settings.options = {
      background = c.background;
      overlay_font = "JetBrainsMono Nerd Font:11";
      overlay_text_color = c.foreground;
      overlay_background_color = c.surface;
      overlay_background_alpha = "cc";
    };
  };

  # ── PDF-Betrachter (Strg+R färbt Seiten in Gogh um) ─────────────────
  programs.zathura = {
    enable = true;
    options = {
      database = "null"; # kein Verlauf, keine Lesezeichen, keine zuletzt gelesene Seite
      font = "JetBrainsMono Nerd Font 11";
      selection-clipboard = "clipboard";
      recolor-lightcolor = h c.background;
      recolor-darkcolor = h c.foreground;
      default-bg = h c.background;
      default-fg = h c.foreground;
      statusbar-bg = h c.surface;
      statusbar-fg = h c.foreground;
      inputbar-bg = h c.background;
      inputbar-fg = h c.foreground;
      notification-bg = h c.surface;
      notification-fg = h c.foreground;
      notification-error-bg = h c.urgent;
      notification-error-fg = h c.foreground;
      notification-warning-bg = h c.warning;
      notification-warning-fg = h c.background;
      highlight-color = h c.warning;
      highlight-active-color = h c.accent;
      completion-bg = h c.surface;
      completion-fg = h c.foreground;
      completion-highlight-bg = h c.accent;
      completion-highlight-fg = h c.background;
      index-bg = h c.background;
      index-fg = h c.foreground;
      index-active-bg = h c.accent;
      index-active-fg = h c.background;
    };
  };

  # ── Standard-Apps ───────────────────────────────────────────────────
  # Hinweis: mimeapps.list wird von Nix verwaltet ("Als Standard festlegen" in Apps wirkt nicht).
  xdg.mimeApps = {
    enable = true;
    defaultApplications =
      defaultsFor "imv.desktop" [
        "image/png"
        "image/jpeg"
        "image/gif"
        "image/webp"
        "image/bmp"
        "image/tiff"
        "image/avif"
        "image/svg+xml"
      ]
      // defaultsFor "org.pwmt.zathura.desktop" [
        "application/pdf"
        "application/epub+zip"
      ]
      // defaultsFor "xarchiver.desktop" [
        "application/zip"
        "application/x-7z-compressed"
        "application/x-tar"
        "application/gzip"
        "application/x-compressed-tar"
        "application/x-xz-compressed-tar"
        "application/x-bzip2-compressed-tar"
        "application/zstd"
        "application/vnd.rar"
        "application/x-rar"
      ]
      // defaultsFor "mpv.desktop" [
        "video/mp4"
        "video/x-matroska"
        "video/webm"
        "video/quicktime"
        "audio/mpeg"
        "audio/flac"
        "audio/ogg"
      ]
      // defaultsFor "brave-browser.desktop" [
        "text/html"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
      ]
      // defaultsFor "pcmanfm.desktop" [ "inode/directory" ];
  };

  # ── App-Starter ─────────────────────────────────────────────────────
  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        font = "JetBrainsMono Nerd Font:size=12";
        terminal = "ghostty -e";
        icon-theme = "Papirus-Dark";
        width = 40;
        lines = 12;
        horizontal-pad = 16;
        vertical-pad = 12;
        inner-pad = 8;
      };
      colors = {
        background = "${c.background}d9"; # durchscheinend, Hyprland macht dahinter unscharf
        text = "${c.foreground}ff";
        prompt = "${c.accent}ff";
        placeholder = "${c.muted}ff";
        input = "${c.foreground}ff";
        match = "${c.accent}ff";
        selection = "${c.accent}33";
        selection-text = "${c.foreground}ff";
        selection-match = "${c.accentAlt}ff";
        border = "${c.accent}ff";
      };
      border = {
        width = 2;
        radius = 14;
      };
    };
  };

  # ── Benachrichtigungen ──────────────────────────────────────────────
  services.mako = {
    enable = true;
    settings = {
      font = "JetBrainsMono Nerd Font 11";
      background-color = "${h c.background}d9"; # durchscheinend (Blur)
      text-color = h c.foreground;
      border-color = h c.accent;
      progress-color = "over ${h c.normal.blue}";
      border-size = 2;
      border-radius = 12;
      padding = "10";
      margin = "10";
      width = 360;
      default-timeout = 6000;

      "urgency=low" = {
        border-color = h c.overlay;
      };
      "urgency=critical" = {
        border-color = h c.urgent;
        default-timeout = 0;
      };
    };
  };

  # ── Hintergrunddienste ──────────────────────────────────────────────
  # Bewusst KEIN Zwischenablage-Verlauf (cliphist o. ä.): Der würde kopierte
  # Passwörter und Tokens dauerhaft auf der Platte speichern.
  services.hyprpolkitagent.enable = true; # Passwort-Dialoge (virt-manager, Mullvad …)
}
