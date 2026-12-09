# Hyprland + Ökosystem (hyprlock, hypridle, hyprpaper)
#
# Seit Hyprland 0.57 gibt es nur noch Lua-Konfiguration (hyprland.lua).
# Die eigentliche Config steht in ./hyprland.lua; davor setzt Nix die Farben
# aus theme/gogh.nix als Lua-Variablen ein.
{
  config,
  pkgs,
  palette,
  ...
}:
let
  c = palette;
  rgba = hex: alpha: "rgba(${hex}${alpha})";
  rgb = hex: "rgb(${hex})";
  font = "JetBrainsMono Nerd Font";

  # Hintergrundbild: Verlauf in Gogh-Farben (eigenes Bild: Pfad unten ersetzen)
  wallpaper = pkgs.runCommand "gogh-wallpaper" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    mkdir -p $out
    magick -size 3840x2160 radial-gradient:'#${c.surface}'-'#${c.background}' $out/wallpaper.png
  '';

  dpms = action: "hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";

  luaPrelude = ''
    -- ── Generiert aus theme/gogh.nix – Farben dort ändern ─────────────
    local theme = {
        active   = "${rgba c.accent "ee"}",
        active2  = "${rgba c.accentAlt "ee"}",
        inactive = "${rgba c.surface "aa"}",
        shadow   = 0x99000000,
    }
    local cursor = { theme = "${config.home.pointerCursor.name}", size = ${toString config.home.pointerCursor.size} }

  '';
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    package = null; # kommt aus dem NixOS-Modul (programs.hyprland)
    portalPackage = null;
    configType = "lua";
    systemd.variables = [ "--all" ];
    extraConfig = luaPrelude + builtins.readFile ./hyprland.lua;
  };

  # ── Sperrbildschirm ─────────────────────────────────────────────────
  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        hide_cursor = true;
        ignore_empty_input = true;
      };

      background = [
        {
          path = "screenshot";
          blur_passes = 3;
          blur_size = 6;
          color = rgb c.background;
        }
      ];

      input-field = [
        {
          size = "320, 50";
          position = "0, -80";
          halign = "center";
          valign = "center";
          outline_thickness = 2;
          outer_color = rgb c.accent;
          inner_color = rgb c.surface;
          font_color = rgb c.foreground;
          check_color = rgb c.warning;
          fail_color = rgb c.urgent;
          fade_on_empty = false;
          font_family = font;
          placeholder_text = "Passwort …";
          fail_text = "Falsches Passwort ($ATTEMPTS)";
        }
      ];

      label = [
        {
          text = "$TIME";
          font_size = 80;
          font_family = font;
          color = rgb c.foreground;
          position = "0, 120";
          halign = "center";
          valign = "center";
        }
        {
          text = "cmd[update:60000] date +'%A, %d. %B'";
          font_size = 20;
          font_family = font;
          color = rgb c.muted;
          position = "0, 40";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

  # ── Bildschirmsperre bei Inaktivität ────────────────────────────────
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = dpms "enable";
        # Standby erst, wenn hyprlock wirklich gesperrt hat – sonst kann der
        # Rechner beim Aufwachen kurz den ungesperrten Desktop zeigen.
        inhibit_sleep = 3;
      };
      listener = [
        {
          timeout = 300; # 5 min → sperren
          on-timeout = "loginctl lock-session";
        }
        {
          timeout = 330; # 5,5 min → Bildschirm aus
          on-timeout = dpms "disable";
          on-resume = dpms "enable";
        }
        {
          # 60 min → herunterfahren (normal, mit Log-Archiv). Danach liegt nichts mehr
          # entschlüsselt im RAM, und die Platte ist nur mit dem LUKS-Passwort lesbar.
          # Läuft etwas, das den Rechner wach hält (Video, Download mit Inhibitor), zählt
          # das als Aktivität.
          timeout = 3600;
          on-timeout = "systemctl poweroff";
        }
      ];
    };
  };

  # ── Hintergrundbild ─────────────────────────────────────────────────
  services.hyprpaper = {
    enable = true;
    settings = {
      splash = false;
      wallpaper = [
        {
          monitor = ""; # alle Monitore
          path = "${wallpaper}/wallpaper.png";
          fit_mode = "cover";
        }
      ];
    };
  };

  # ── Nachtlicht ──────────────────────────────────────────────────────
  # Abends wärmere Farben (weniger Blaulicht), morgens wieder normal.
  # Wärmer = kleinere Kelvin-Zahl (6500 = neutral, 3500 = sehr warm).
  services.hyprsunset = {
    enable = true;
    settings.profile = [
      {
        time = "7:00";
        identity = true; # tagsüber: keine Farbänderung
      }
      {
        time = "20:00";
        temperature = 4500;
      }
    ];
  };
}
