# Hyprland + Ökosystem (hyprlock, hypridle, hyprpaper)
#
# Seit Hyprland 0.57 gibt es nur noch Lua-Konfiguration (hyprland.lua).
# Die eigentliche Config steht in ./hyprland.lua; davor setzt Nix die Farben
# aus theme/rose-pine.nix als Lua-Variablen ein.
{
  config,
  lib,
  osConfig,
  pkgs,
  palette,
  ...
}:
let
  c = palette;
  rgba = hex: alpha: "rgba(${hex}${alpha})";
  rgb = hex: "rgb(${hex})";
  font = "JetBrainsMono Nerd Font";

  # Hintergrundbild: weiche Farbwolken in Rosé-Pine-Farben (Aurora) auf dem dunklen Hintergrund.
  # Klein gemalt, unscharf gemacht und hochskaliert (schnell); feines Rauschen gegen
  # Farbstufen. Eigenes Bild: unten bei services.hyprpaper den Pfad ersetzen.
  wallpaper = pkgs.runCommand "${c.slug}-wallpaper" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    mkdir -p $out
    magick -size 480x270 xc:'#${c.background}' \
      -fill '#${c.accent}88'         -draw 'ellipse 110,70 150,80 0,360' \
      -fill '#${c.deep}77'           -draw 'ellipse 380,210 160,90 0,360' \
      -fill '#${c.accentAlt}55'      -draw 'ellipse 340,40 90,55 0,360' \
      -fill '#${c.success}44'        -draw 'ellipse 150,240 120,60 0,360' \
      -blur 0x45 -resize '3840x2160!' \
      -attenuate 0.05 +noise Gaussian \
      PNG24:$out/wallpaper.png
  '';

  dpms = action: "hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";

  # Für die Hyprland-Berechtigungen: genau dieses Paket im Nix-Store, nicht irgendein
  # Programm gleichen Namens (Hyprland vergleicht mit dem Pfad des laufenden Programms)
  inStore = pkg: lib.escapeRegex "${pkg}" + "/.*";

  luaPrelude = ''
    -- ── Generiert aus theme/rose-pine.nix – Farben dort ändern ────────
    local theme = {
        active         = "${rgba c.accent "ee"}",
        active2        = "${rgba c.accentAlt "ee"}",
        inactive       = "${rgba c.surface "aa"}",
        shadow         = "rgba(000000aa)",
        shadowInactive = "rgba(00000055)",
        glow           = "${rgba c.accent "38"}",
        none           = "rgba(00000000)",
    }
    local cursor = { theme = "${config.home.pointerCursor.name}", size = ${toString config.home.pointerCursor.size} }
    -- In einer VM (my.vmGuest) rechnet die Grafik meist auf der CPU: Effekte sparsamer
    local vm = ${lib.boolToString (osConfig.my.vmGuest != "none")}
    -- Dürfen den Bildschirm ohne Rückfrage aufnehmen (hyprland.lua → BERECHTIGUNGEN)
    local trusted = {
        [[${inStore pkgs.grim}]],
        [[${inStore config.programs.hyprlock.package}]],
        [[${inStore osConfig.programs.hyprland.portalPackage}]],
    }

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
