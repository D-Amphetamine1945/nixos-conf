# Terminal & Shell: Ghostty (Ersatz: foot), zsh, Starship, bat, btop
{
  lib,
  palette,
  username,
  ...
}:
let
  c = palette;
  h = hex: "#${hex}";
in
{
  # ── Ghostty mit Gogh-Theme ──────────────────────────────────────────
  programs.ghostty = {
    enable = true;
    enableZshIntegration = true;
    themes.gogh = {
      palette = lib.imap0 (i: hex: "${toString i}=#${hex}") c.ansi;
      background = c.background;
      foreground = c.foreground;
      cursor-color = c.cursor;
      selection-background = c.overlay;
      selection-foreground = c.foreground;
    };
    settings = {
      theme = "gogh";
      font-family = "JetBrainsMono Nerd Font";
      font-size = 12;
      window-padding-x = 10;
      window-padding-y = 10;
      window-decoration = "none"; # Hyprland übernimmt die Rahmen
      confirm-close-surface = false;
    };
  };

  # ── foot: Ersatz-Terminal (Super + Shift + Enter) ───────────────────
  # Zeichnet auf der CPU und braucht weder GTK noch OpenGL. Läuft deshalb auch, wenn Ghostty
  # nicht startet (z. B. in einer VM ohne passende 3D-Grafik).
  programs.foot = {
    enable = true;
    settings = {
      main = {
        font = "JetBrainsMono Nerd Font:size=12";
        pad = "10x10";
      };
      colors-dark = {
        background = c.background;
        foreground = c.foreground;
        cursor = "${c.background} ${c.cursor}"; # Text unter dem Cursor, Cursor
        selection-background = c.overlay;
        selection-foreground = c.foreground;
      }
      # regular0–7 und bright0–7 aus den 16 Terminalfarben
      // builtins.listToAttrs (
        lib.imap0 (i: hex: {
          name = if i < 8 then "regular${toString i}" else "bright${toString (i - 8)}";
          value = hex;
        }) c.ansi
      );
    };
  };

  # ── zsh ─────────────────────────────────────────────────────────────
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    history = {
      # Nur im RAM, gilt bis zum Herunterfahren; dann verschlüsselt ins Log-Archiv
      # (modules/hardening/traces.nix, modules/services/log-archive.nix)
      path = "/run/session-history/${username}/zsh_history";
      size = 50000;
      save = 50000;
      ignoreDups = true;
      share = true;
    };
    shellAliases = {
      ll = "ls -lah --color=auto";
      rebuild = "nh os switch"; # Config anwenden
      update = "nh os switch --update"; # flake.lock aktualisieren + anwenden
      secrets = "(cd ~/nixos-conf && sops secrets/secrets.yaml)"; # Secrets bearbeiten
    };
  };

  # Prompt – nutzt die Terminalfarben, ist also automatisch Gogh
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
  };

  # bat: "ansi" = Terminalfarben (Gogh)
  programs.bat = {
    enable = true;
    config.theme = "ansi";
  };

  # ── btop mit Gogh-Theme ─────────────────────────────────────────────
  programs.btop = {
    enable = true;
    settings = {
      color_theme = "gogh";
      theme_background = false;
    };
    themes.gogh = ''
      theme[main_bg]="${h c.background}"
      theme[main_fg]="${h c.foreground}"
      theme[title]="${h c.foreground}"
      theme[hi_fg]="${h c.accent}"
      theme[selected_bg]="${h c.surface}"
      theme[selected_fg]="${h c.foreground}"
      theme[inactive_fg]="${h c.overlay}"
      theme[graph_text]="${h c.muted}"
      theme[meter_bg]="${h c.surface}"
      theme[proc_misc]="${h c.accentAlt}"
      theme[cpu_box]="${h c.accent}"
      theme[mem_box]="${h c.success}"
      theme[net_box]="${h c.bright.magenta}"
      theme[proc_box]="${h c.accentAlt}"
      theme[div_line]="${h c.overlay}"
      theme[temp_start]="${h c.success}"
      theme[temp_mid]="${h c.warning}"
      theme[temp_end]="${h c.urgent}"
      theme[cpu_start]="${h c.success}"
      theme[cpu_mid]="${h c.warning}"
      theme[cpu_end]="${h c.urgent}"
      theme[free_start]="${h c.normal.green}"
      theme[free_mid]="${h c.success}"
      theme[free_end]="${h c.accentAlt}"
      theme[cached_start]="${h c.normal.blue}"
      theme[cached_mid]="${h c.accent}"
      theme[cached_end]="${h c.accentAlt}"
      theme[available_start]="${h c.normal.yellow}"
      theme[available_mid]="${h c.warning}"
      theme[available_end]="${h c.foreground}"
      theme[used_start]="${h c.normal.red}"
      theme[used_mid]="${h c.urgent}"
      theme[used_end]="${h c.warning}"
      theme[download_start]="${h c.normal.magenta}"
      theme[download_mid]="${h c.bright.magenta}"
      theme[download_end]="${h c.foreground}"
      theme[upload_start]="${h c.normal.cyan}"
      theme[upload_mid]="${h c.accentAlt}"
      theme[upload_end]="${h c.foreground}"
      theme[process_start]="${h c.normal.blue}"
      theme[process_mid]="${h c.accent}"
      theme[process_end]="${h c.accentAlt}"
    '';
  };
}
