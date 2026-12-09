# Terminal & Shell: Ghostty (Ersatz: foot), zsh, Starship, fzf, eza, zoxide, fastfetch, bat, btop
{
  lib,
  pkgs,
  palette,
  username,
  ...
}:
let
  c = palette;
  h = hex: "#${hex}";

  # Nerd-Font-Symbol aus Codepoint (z. B. nf "f313" = NixOS-Schneeflocke)
  nf = code: builtins.fromJSON ''"\u${code}"'';

  # Starship: Text als Insel mit runden Enden. Farben aus der Palette unten.
  pill =
    bg: fg: text:
    "[${nf "e0b6"}](${bg})[${text}](bg:${bg} fg:${fg})[${nf "e0b4"}](${bg}) ";

  # Ghostty in VMware/VirtualBox (Grafiktreiber vmwgfx): Hyprland kann dort die GPU-Puffer
  # (dmabuf) von OpenGL-Programmen nicht übernehmen und trennt sie sofort. Ghostty endet dann
  # mit "Broken pipe" bzw. "Lost connection to Wayland compositor". In dem Fall zeichnet
  # Ghostty auf der CPU (Mesa llvmpipe); Hyprland selbst nutzt die Grafik weiter. Auf echter
  # Hardware ändert sich nichts. https://github.com/hyprwm/aquamarine/issues/360
  # Menüeintrag, D-Bus- und systemd-Start zeigen ebenfalls auf diesen Starter.
  ghostty = pkgs.symlinkJoin {
    name = "ghostty-${pkgs.ghostty.version}";
    paths = [ pkgs.ghostty ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/ghostty \
        --run 'if [ -e /sys/module/vmwgfx ]; then export LIBGL_ALWAYS_SOFTWARE=1; fi'

      for f in $out/share/applications/*.desktop $out/share/dbus-1/services/*.service \
        $out/share/systemd/user/*.service; do
        [ -L "$f" ] || continue
        orig=$(readlink -f "$f")
        rm "$f"
        sed 's|${pkgs.ghostty}/bin/ghostty|'"$out"'/bin/ghostty|g' "$orig" > "$f"
      done
    '';
    passthru = {
      inherit (pkgs.ghostty) shell_integration terminfo vim;
    };
    inherit (pkgs.ghostty) meta;
  };
in
{
  # ── Ghostty mit Rosé-Pine-Theme ─────────────────────────────────────
  programs.ghostty = {
    enable = true;
    package = ghostty;
    enableZshIntegration = true;
    themes.${c.slug} = {
      palette = lib.imap0 (i: hex: "${toString i}=#${hex}") c.ansi;
      background = c.background;
      foreground = c.foreground;
      cursor-color = c.cursor;
      selection-background = c.overlay;
      selection-foreground = c.foreground;
    };
    settings = {
      theme = c.slug;
      font-family = "JetBrainsMono Nerd Font";
      font-size = 12;
      window-padding-x = 10;
      window-padding-y = 10;
      window-decoration = "none"; # Hyprland übernimmt die Rahmen
      window-padding-balance = true;
      background-opacity = 0.88; # durchscheinend, Hyprland macht den Hintergrund unscharf
      cursor-style = "bar";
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
        alpha = 0.88; # durchscheinend wie Ghostty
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
    autocd = true; # Ordnername allein wechselt hinein

    # Vorschlag aus dem Verlauf in grau, → übernimmt ihn
    autosuggestion = {
      enable = true;
      highlight = "fg=${h c.dim}";
    };

    # ↑ / ↓ suchen Befehle, die so anfangen wie das bisher Getippte
    historySubstringSearch.enable = true;

    # Befehle grün, unbekannte rot, Pfade unterstrichen, Texte gelb
    syntaxHighlighting = {
      enable = true;
      styles = {
        command = "fg=${h c.success}";
        builtin = "fg=${h c.success}";
        alias = "fg=${h c.success}";
        function = "fg=${h c.success}";
        arg0 = "fg=${h c.success}";
        precommand = "fg=${h c.success},italic";
        unknown-token = "fg=${h c.urgent}";
        reserved-word = "fg=${h c.bright.magenta}";
        path = "fg=${h c.accentAlt},underline";
        single-quoted-argument = "fg=${h c.warning}";
        double-quoted-argument = "fg=${h c.warning}";
        dollar-quoted-argument = "fg=${h c.warning}";
        single-hyphen-option = "fg=${h c.accent}";
        double-hyphen-option = "fg=${h c.accent}";
        comment = "fg=${h c.dim},italic";
      };
    };

    initContent = lib.mkMerge [
      # fzf-tab: Tab-Vervollständigung als durchsuchbare Liste mit Vorschau. Muss nach
      # compinit (Stufe 570) und vor zsh-autosuggestions (700) geladen werden.
      (lib.mkOrder 650 ''
        source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
      '')
      ''
        # Vervollständigung: Groß-/Kleinschreibung egal, Farben wie bei ls, Gruppen mit < >
        zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
        zstyle ':completion:*' list-colors "''${(s.:.)LS_COLORS}"
        zstyle ':completion:*:descriptions' format '[%d]'
        zstyle ':completion:*' menu no
        zstyle ':fzf-tab:*' use-fzf-default-opts yes
        zstyle ':fzf-tab:*' switch-group '<' '>'
        zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons=always $realpath'
        zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'eza -1 --color=always --icons=always $realpath'

        # Strg + ← / →: wortweise springen, Strg + Entf: Wort löschen
        bindkey '^[[1;5C' forward-word
        bindkey '^[[1;5D' backward-word
        bindkey '^[[3;5~' kill-word

        # Systeminfo beim Öffnen eines Terminalfensters (nicht in Unter-Shells, nicht in VS Code).
        # Abschalten: diesen Block löschen.
        if [[ -z $FASTFETCH_SHOWN && $TERM_PROGRAM != vscode ]]; then
          export FASTFETCH_SHOWN=1
          fastfetch
        fi
      ''
    ];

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
      ll = "eza -la"; # ls/ll/la/lt kommen von eza (mit Symbolen und Git-Status)
      tree = "eza --tree";
      cat = "bat --paging=never --style=plain"; # mit Syntaxfarben
      rebuild = "nh os switch"; # Config anwenden
      update = "nh os switch --update"; # flake.lock aktualisieren + anwenden
      secrets = "(cd ~/nixos-conf && sops secrets/secrets.yaml)"; # Secrets bearbeiten
    };
  };

  # ── Prompt (Starship) ───────────────────────────────────────────────
  # Zeile 1: Inseln mit System, Ordner, Git-Zweig, dazu Änderungen und Umgebung (nix-shell,
  # Rust, Node, Python); rechts Dauer langer Befehle und Uhrzeit. Zeile 2: Eingabe.
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      add_newline = true;
      palette = c.slug;
      palettes.${c.slug} = {
        bg = h c.background;
        fg = h c.foreground;
        surface = h c.surface;
        overlay = h c.overlay;
        muted = h c.muted;
        accent = h c.accent;
        accent2 = h c.accentAlt;
        green = h c.success;
        yellow = h c.warning;
        red = h c.urgent;
        magenta = h c.bright.magenta;
      };

      format = lib.concatStrings [
        "$os"
        "$directory"
        "$git_branch"
        "$git_status"
        "$nix_shell"
        "$rust"
        "$nodejs"
        "$python"
        "$fill"
        "$cmd_duration"
        "$time"
        "$line_break"
        "$character"
      ];

      os = {
        disabled = false;
        symbols.NixOS = nf "f313";
        format = pill "accent" "bg" " $symbol ";
      };
      directory = {
        format = pill "surface" "fg" " $path$read_only ";
        truncation_length = 3;
        truncation_symbol = "…/";
        read_only = " ${nf "f023"}";
      };
      git_branch = {
        symbol = nf "e725";
        format = pill "overlay" "accent2" " $symbol $branch ";
      };
      git_status = {
        format = "([$all_status$ahead_behind]($style) )";
        style = "yellow";
      };
      nix_shell = {
        symbol = "${nf "f313"} ";
        style = "magenta";
      };
      rust = {
        symbol = "${nf "e7a8"} ";
        format = "[$symbol($version)]($style) ";
        style = "red";
      };
      nodejs = {
        symbol = "${nf "e718"} ";
        format = "[$symbol($version)]($style) ";
        style = "green";
      };
      python = {
        symbol = "${nf "e73c"} ";
        format = "[$symbol($version)( \\($virtualenv\\))]($style) ";
        style = "yellow";
      };
      fill.symbol = " ";
      cmd_duration = {
        min_time = 2000; # erst ab 2 s anzeigen
        format = "[${nf "f252"} $duration]($style) ";
        style = "yellow";
      };
      time = {
        disabled = false;
        time_format = "%H:%M";
        format = "[${nf "f017"} $time]($style)";
        style = "muted";
      };
      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❯](bold red)";
        vimcmd_symbol = "[❮](bold accent)";
      };
    };
  };

  # ── Helfer für die Shell ────────────────────────────────────────────
  # fzf: Strg + R durchsucht den Verlauf, Strg + T Dateien, Alt + C Ordner
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    defaultOptions = [
      "--height=45%"
      "--layout=reverse"
      "--border=rounded"
      "--info=inline-right"
      "--prompt='${nf "f002"}  '"
      "--pointer=▌"
      "--marker=▏"
      "--scrollbar=│"
    ];
    colors = {
      bg = "-1"; # Terminal-Hintergrund (durchscheinend)
      "bg+" = h c.surface;
      fg = h c.foreground;
      "fg+" = h c.foreground;
      hl = h c.accent;
      "hl+" = h c.accentAlt;
      info = h c.muted;
      prompt = h c.accent;
      pointer = h c.accent;
      marker = h c.success;
      spinner = h c.accentAlt;
      header = h c.accent;
      border = h c.overlay;
      gutter = "-1";
    };
  };

  # eza statt ls: Symbole, Git-Status, Ordner zuerst
  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    icons = "auto";
    git = true;
    extraOptions = [ "--group-directories-first" ];
  };

  # zoxide: `cd` merkt sich Ordner und springt mit einem Teil des Namens hin
  # (`cd conf` → ~/nixos-conf). Die Liste liegt nur im RAM (home/traces.nix).
  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
    options = [ "--cmd cd" ];
  };

  # Farben für ls und die Vervollständigung (LS_COLORS)
  programs.dircolors = {
    enable = true;
    enableZshIntegration = true;
  };

  # Systeminfo mit NixOS-Logo (beim Öffnen eines Terminals, siehe initContent oben)
  programs.fastfetch = {
    enable = true;
    settings = {
      logo = {
        source = "nixos_small";
        color = {
          "1" = "blue";
          "2" = "cyan";
        };
        padding = {
          top = 1;
          right = 3;
        };
      };
      display = {
        separator = "  ";
        color.keys = "blue";
      };
      modules = [
        "break"
        {
          type = "os";
          key = nf "f313";
        }
        {
          type = "kernel";
          key = nf "f17c";
        }
        {
          type = "wm";
          key = nf "f2d0";
        }
        {
          type = "shell";
          key = nf "f120";
        }
        {
          type = "terminal";
          key = nf "f489";
        }
        {
          type = "packages";
          key = nf "f487";
        }
        {
          type = "memory";
          key = nf "f2db";
        }
        {
          type = "uptime";
          key = nf "f017";
        }
        "break"
        {
          type = "colors";
          symbol = "circle";
        }
      ];
    };
  };

  # bat: "ansi" = Terminalfarben (Rosé Pine)
  programs.bat = {
    enable = true;
    config.theme = "ansi";
  };

  # ── btop mit Rosé-Pine-Theme ────────────────────────────────────────
  programs.btop = {
    enable = true;
    settings = {
      color_theme = c.slug;
      theme_background = false;
    };
    themes.${c.slug} = ''
      theme[main_bg]="${h c.background}"
      theme[main_fg]="${h c.foreground}"
      theme[title]="${h c.foreground}"
      theme[hi_fg]="${h c.accent}"
      theme[selected_bg]="${h c.surface}"
      theme[selected_fg]="${h c.foreground}"
      theme[inactive_fg]="${h c.dim}"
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
