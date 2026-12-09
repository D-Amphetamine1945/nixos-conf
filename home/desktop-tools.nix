# Desktop-Helfer: Launcher, Benachrichtigungen, Polkit,
# Dateimanager, Archive, Bild- und PDF-Betrachter, Standard-Apps
{ pkgs, palette, ... }:
let
  c = palette;
  h = hex: "#${hex}";

  # Standard-Apps pro Dateityp (Doppelklick in PCManFM, Links usw.)
  defaultsFor = app: types: builtins.listToAttrs (map (t: { name = t; value = app; }) types);

  # ── Metadaten (mat2) ────────────────────────────────────────────────
  # Fotos, PDFs, Office-Dokumente, Audio und Video tragen oft Metadaten: Kamera, GPS-Position,
  # Autor, Software, Bearbeitungszeiten. Vor dem Teilen in PCManFM: Rechtsklick → „Metadaten
  # entfernen“ legt eine bereinigte Kopie daneben (bild.jpg → bild.cleaned.jpg), das Original
  # bleibt. „Metadaten anzeigen“ zeigt, was drinsteht.
  mat2Bin = "${pkgs.mat2}/bin/mat2";
  notify = "${pkgs.libnotify}/bin/notify-send";

  mat2Clean = pkgs.writeShellScript "mat2-clean" ''
    # Dateinamen für die Benachrichtigung (mako liest sie als Markup)
    esc() { printf '%s' "$1" | ${pkgs.gnused}/bin/sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }
    ok=0
    failed=
    for f in "$@"; do
      if ${mat2Bin} -- "$f" >/dev/null 2>&1; then
        ok=$((ok + 1))
      else
        failed="$failed
    $(esc "''${f##*/}")"
      fi
    done
    if [ -z "$failed" ]; then
      ${notify} -a mat2 "Metadaten entfernt" "$ok Datei(en): bereinigte Kopie (*.cleaned.*) daneben"
    else
      ${notify} -a mat2 -u critical "Metadaten nicht überall entfernt" \
        "$ok bereinigt. Format nicht unterstützt oder Fehler:$failed"
    fi
  '';

  mat2Show = pkgs.writeShellScript "mat2-show" ''
    for f in "$@"; do
      printf '── %s\n' "''${f##*/}"
      ${mat2Bin} --show -- "$f" 2>&1
      echo
    done | ${pkgs.less}/bin/less
  '';

  # Rechtsklick-Aktionen für PCManFM (Format: FileManager-Actions)
  fileAction = name: tooltip: icon: exec: ''
    [Desktop Entry]
    Type=Action
    Name=${name}
    Tooltip=${tooltip}
    Icon=${icon}
    Profiles=files;

    [X-Action-Profile files]
    Name=${name}
    MimeTypes=all/allfiles;
    Exec=${exec} %F
  '';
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
    mat2 # Metadaten entfernen (auch im Terminal: mat2 datei.jpg)
  ];

  # Rechtsklick in PCManFM (mat2, oben)
  xdg.dataFile."file-manager/actions/mat2-clean.desktop".text =
    fileAction "Metadaten entfernen" "Bereinigte Kopie ohne Metadaten daneben anlegen (mat2)"
      "edit-clear-all"
      "${mat2Clean}";
  xdg.dataFile."file-manager/actions/mat2-show.desktop".text =
    fileAction "Metadaten anzeigen" "Metadaten der Datei anzeigen (mat2)" "document-properties"
      "ghostty -e ${mat2Show}";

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

  # ── PDF-Betrachter (Strg+R färbt Seiten in Rosé Pine um) ────────────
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
        background = "${c.background}b3"; # Glas: Hyprland macht dahinter unscharf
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
        radius = 6;
      };
    };
  };

  # ── Benachrichtigungen ──────────────────────────────────────────────
  services.mako = {
    enable = true;
    settings = {
      font = "JetBrainsMono Nerd Font 11";
      background-color = "${h c.background}b3"; # Glas (Blur)
      text-color = h c.foreground;
      border-color = h c.accent;
      progress-color = "over ${h c.deep}";
      border-size = 2;
      border-radius = 6;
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

      # „Nicht stören“ (Kontrollzentrum, oder `makoctl mode -t do-not-disturb`): Hinweise
      # unsichtbar, kritische (Dringlichkeit „critical“) erscheinen trotzdem
      "mode=do-not-disturb" = {
        invisible = 1;
      };
      "mode=do-not-disturb urgency=critical" = {
        invisible = 0;
      };
    };
  };

  # ── Hintergrunddienste ──────────────────────────────────────────────
  # Bewusst KEIN Zwischenablage-Verlauf (cliphist o. ä.): Der würde kopierte
  # Passwörter und Tokens dauerhaft auf der Platte speichern.
  services.hyprpolkitagent.enable = true; # Passwort-Dialoge (virt-manager, Mullvad …)
}
