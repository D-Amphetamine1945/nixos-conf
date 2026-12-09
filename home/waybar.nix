# Statusleiste (Waybar) in Rosé-Pine-Farben
{
  lib,
  osConfig,
  pkgs,
  palette,
  ...
}:
let
  c = palette;
  h = hex: "#${hex}";

  # Nerd-Font-Symbol aus Codepoint (z. B. nf "f023" = Schloss, nf "f0599" = Sonne).
  # Codepoints über FFFF (Material Design, fünfstellig) braucht JSON als Surrogatpaar.
  nf =
    code:
    let
      n = (builtins.fromTOML "v = 0x${code}").v;
      hi = lib.toHexString (55296 + (n - 65536) / 1024); # D800 + obere 10 Bit
      lo = lib.toHexString (56320 + lib.mod (n - 65536) 1024); # DC00 + untere 10 Bit
    in
    builtins.fromJSON (if n < 65536 then ''"\u${code}"'' else ''"\u${hi}\u${lo}"'');

  # Terminal für Klicks; Ghostty, sonst foot (falls Ghostty z. B. in einer VM nicht startet)
  terminal = pkgs.writeShellScript "waybar-terminal" ''
    ghostty -e "$@" || exec foot "$@"
  '';

  mullvadStatus = pkgs.writeShellScript "waybar-mullvad" ''
    s=$(mullvad status 2>/dev/null | head -n1)
    case "$s" in
      Connected*)  cls=connected;    txt="${nf "f023"} VPN" ;;
      Connecting*) cls=connecting;   txt="${nf "f023"} …" ;;
      *)           cls=disconnected; txt="${nf "f09c"} VPN aus" ;;
    esac
    printf '{"text":"%s","class":"%s","tooltip":"%s"}\n' "$txt" "$cls" "''${s:-Mullvad-Dienst nicht erreichbar}"
  '';

  # ── Wetter ──────────────────────────────────────────────────────────
  # Daten von Open-Meteo (frei, ohne Konto). Der Ort steht verschlüsselt in sops unter
  # weather/location ("Ort, Land"), damit er nicht im öffentlichen Repo steht. Das Skript
  # liest ihn zur Laufzeit aus /run/secrets; Ort und Koordinaten bleiben nur im RAM.
  weatherIcons = {
    sunny = nf "f0599";
    night = nf "f0594";
    partly = nf "f0595";
    nightPartly = nf "f0f31";
    cloudy = nf "f0590";
    fog = nf "f0591";
    rainy = nf "f0597";
    pouring = nf "f0596";
    sleet = nf "f067f";
    snowy = nf "f0598";
    storm = nf "f067e";
  };

  # Antwort der Geocoding-API → "latitude=…&longitude=…". Nimmt den ersten Treffer, zu dem
  # die Angaben nach dem Komma passen (Land, Ländercode oder Bundesland), sonst den ersten.
  geocodeJq = pkgs.writeText "waybar-weather-geocode.jq" ''
    ($ENV.PLACE | split(",") | map(trim | ascii_downcase) | .[1:]) as $hints
    | [.results[]?] as $all
    | ([$all[] | select([.country, .country_code, .admin1, .admin2] | map(. // "" | ascii_downcase) | any(IN($hints[])))] | first)
      // $all[0]
      // empty
    | "latitude=\(.latitude)&longitude=\(.longitude)"
  '';

  # Antwort der Wetter-API → Waybar-JSON (Text in der Leiste, Vorhersage im Tooltip)
  weatherJq =
    let
      i = weatherIcons;
    in
    pkgs.writeText "waybar-weather.jq" ''
      def deg: round | if . == 0 then 0 else . end | "\(.)°"; # ohne "-0°"
      def lpad($n): if length < $n then " " * ($n - length) + . else . end;
      def rpad($n): if length < $n then . + " " * ($n - length) else . end;

      # WMO-Wettercode → Symbol / Beschreibung
      def icon($day):
        if . == 0 then (if $day then "${i.sunny}" else "${i.night}" end)
        elif . <= 2 then (if $day then "${i.partly}" else "${i.nightPartly}" end)
        elif . == 3 then "${i.cloudy}"
        elif . == 45 or . == 48 then "${i.fog}"
        elif . == 65 or . == 82 then "${i.pouring}"
        elif . == 56 or . == 57 or . == 66 or . == 67 then "${i.sleet}"
        elif (. >= 71 and . <= 77) or . == 85 or . == 86 then "${i.snowy}"
        elif . >= 95 then "${i.storm}"
        elif . >= 51 then "${i.rainy}"
        else "${i.cloudy}"
        end;
      def desc:
        tostring as $code
        | {
            "0": "Klar",
            "1": "Überwiegend klar",
            "2": "Teilweise bewölkt",
            "3": "Bedeckt",
            "45": "Nebel",
            "48": "Nebel mit Reif",
            "51": "Leichter Nieselregen",
            "53": "Nieselregen",
            "55": "Starker Nieselregen",
            "56": "Gefrierender Nieselregen",
            "57": "Gefrierender Nieselregen",
            "61": "Leichter Regen",
            "63": "Regen",
            "65": "Starker Regen",
            "66": "Gefrierender Regen",
            "67": "Gefrierender Regen",
            "71": "Leichter Schneefall",
            "73": "Schneefall",
            "75": "Starker Schneefall",
            "77": "Schneegriesel",
            "80": "Leichte Regenschauer",
            "81": "Regenschauer",
            "82": "Heftige Regenschauer",
            "85": "Schneeschauer",
            "86": "Starke Schneeschauer",
            "95": "Gewitter",
            "96": "Gewitter mit Hagel",
            "99": "Gewitter mit starkem Hagel"
          }
        | .[$code] // "Unbekannt";

      .current as $now
      | .daily as $d
      | ($ENV.PLACE | split(",") | .[0] | trim | @html) as $name
      | {
          text: "\($now.weather_code | icon($now.is_day == 1))  \($now.temperature_2m | deg)",
          tooltip: (
            [
              "<b>\($name)</b>  \($now.weather_code | desc)",
              "Gefühlt \($now.apparent_temperature | deg)  ·  Luftfeuchte \($now.relative_humidity_2m) %  ·  Wind \($now.wind_speed_10m | round) km/h",
              ""
            ]
            + [
              range(0; $d.time | length) as $k
              | ((["Heute", "Morgen", "Übermorgen"] | .[$k]) // $d.time[$k] | rpad(12))
                + "\($d.weather_code[$k] | icon(true))  "
                + "\($d.temperature_2m_min[$k] | deg | lpad(4)) / \($d.temperature_2m_max[$k] | deg | lpad(4))"
                + "   Regen \($d.precipitation_probability_max[$k] // 0 | tostring | lpad(3)) %"
            ]
            | join("\n")
          )
        }
    '';

  weatherQuery = lib.concatStringsSep "&" [
    "current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
    "daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
    "timezone=auto"
    "forecast_days=3"
  ];

  # Läuft dauerhaft und gibt alle 15 Minuten eine Zeile aus
  weather = pkgs.writeShellScript "waybar-weather" ''
    set -uo pipefail
    PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.curl
        pkgs.jq
      ]
    }
    secret=${osConfig.sops.secrets."weather/location".path}

    # Ort und URLs nie als Argument übergeben (Befehlszeilen sieht jeder Prozess per ps):
    # jq bekommt den Ort als Umgebungsvariable, curl die URL über stdin.
    get() { printf 'url = "%s"\n' "$1" | curl -fsL --max-time 20 --config -; }

    PLACE=$(cat "$secret" 2>/dev/null) || PLACE=
    if [ -z "$PLACE" ]; then
      echo "waybar-weather: kein Ort in $secret (sops: weather/location)" >&2
      exit 1
    fi
    export PLACE

    coords=
    while :; do
      if [ -z "$coords" ]; then
        url=$(jq -rn '"https://geocoding-api.open-meteo.com/v1/search?name=\($ENV.PLACE | split(",") | .[0] | trim | @uri)&count=10&language=en&format=json"')
        coords=$(get "$url" | jq -r -f ${geocodeJq}) || coords=
      fi
      if [ -n "$coords" ] &&
        out=$(get "https://api.open-meteo.com/v1/forecast?$coords&${weatherQuery}" | jq -c -f ${weatherJq}) &&
        [ -n "$out" ]; then
        printf '%s\n' "$out"
        sleep 900
      else
        sleep 120 # offline, z. B. direkt nach dem Anmelden, solange das VPN verbindet
      fi
    done
  '';
in
{
  programs.waybar = {
    enable = true;
    systemd.enable = true; # startet automatisch mit Hyprland

    # Schwebende Inseln (links, Mitte, rechts) mit Abstand zum Rand, durchscheinend; Hyprland
    # macht den Hintergrund dahinter unscharf (Layer-Regel in hyprland.lua).
    settings.main = {
      layer = "top";
      position = "top";
      height = 34;
      spacing = 4;
      margin-top = 8;
      margin-left = 14;
      margin-right = 14;

      # Workspaces als Punkte, der aktive wird zur Pille
      "hyprland/workspaces" = {
        format = "{icon}";
        format-icons = {
          default = nf "f10c"; # Kreis
          active = nf "f111"; # gefüllter Kreis
          urgent = nf "f06a"; # Ausrufezeichen
        };
        persistent-workspaces."*" = 5;
      };

      modules-left = [
        "hyprland/workspaces"
        "hyprland/window"
      ];
      modules-center = [
        "clock"
        "custom/weather"
      ];
      modules-right = [
        "custom/mullvad"
        "network"
        "pulseaudio"
        "group/system"
        "tray"
        "custom/power"
      ];

      "hyprland/window" = {
        max-length = 60;
        separate-outputs = true;
      };

      clock = {
        format = "${nf "f017"}  {:%a %d.%m.  %H:%M}";
        tooltip-format = "<tt>{calendar}</tt>";
      };

      # Wetter am aktuellen Ort, Vorhersage im Tooltip (Skript oben)
      "custom/weather" = {
        exec = "${weather}";
        return-type = "json";
        restart-interval = 300; # falls das Skript endet, z. B. ohne Ort in sops
      };

      "custom/mullvad" = {
        exec = "${mullvadStatus}";
        return-type = "json";
        interval = 5;
        on-click = "mullvad-vpn";
      };

      # Nur das Symbol; Adresse und Netzname im Tooltip
      network = {
        format = nf "f0200"; # Kabel (auch VPN-Tunnel)
        format-wifi = "{icon}";
        format-icons = [
          (nf "f092f")
          (nf "f091f")
          (nf "f0922")
          (nf "f0925")
          (nf "f0928")
        ]; # WLAN-Empfang
        format-disconnected = "${nf "f071"}  offline";
        tooltip-format = "{ifname}: {ipaddr}/{cidr}";
        tooltip-format-wifi = "{essid} ({signalStrength} %)\n{ifname}: {ipaddr}/{cidr}";
        tooltip-format-disconnected = "Keine Verbindung";
        on-click = "nm-connection-editor"; # WLAN wählen: Netzwerk-Symbol im Tray
      };

      pulseaudio = {
        format = "{icon}  {volume}%";
        format-muted = "${nf "f026"}  stumm";
        format-icons.default = [
          (nf "f026")
          (nf "f027")
          (nf "f028")
        ];
        on-click = "pwvucontrol";
      };

      # CPU, Arbeitsspeicher und Platte als eine Kapsel (CSS: #system)
      "group/system" = {
        orientation = "inherit";
        modules = [
          "cpu"
          "memory"
          "disk"
        ];
      };

      cpu = {
        format = "${nf "f2db"}  {usage}%";
        interval = 5;
        states = {
          warning = 80;
          critical = 95;
        };
      };

      memory = {
        format = "${nf "f035b"}  {percentage}%";
        tooltip-format = "Arbeitsspeicher: {used:0.1f} von {total:0.1f} GiB belegt\nzram-Swap: {swapUsed:0.1f} von {swapTotal:0.1f} GiB";
        interval = 5;
        states = {
          warning = 80;
          critical = 90;
        };
      };

      # Belegung der Systemplatte; ab 80 % gelb, ab 90 % rot. Klick: gdu zeigt, was wie viel
      # Platz belegt (Pfeiltasten, Enter = Ordner öffnen, d = löschen, q = beenden).
      # Alte Systemstände räumt nh regelmäßig weg (modules/system/core.nix); sofort: `nh clean all --keep 5`
      disk = {
        path = "/";
        format = "${nf "f0a0"}  {percentage_used}%";
        tooltip-format = "{used} von {total} belegt, {free} frei";
        interval = 60;
        states = {
          warning = 80;
          critical = 90;
        };
        on-click = "${terminal} ${pkgs.gdu}/bin/gdu -x /";
      };

      tray.spacing = 8;

      "custom/power" = {
        format = nf "f011";
        tooltip = false;
        on-click = "powermenu"; # home/powermenu.nix
      };
    };

    style = ''
      * {
        font-family: "JetBrainsMono Nerd Font", "Noto Sans", sans-serif;
        font-size: 13px;
        border: none;
        border-radius: 0;
        min-height: 0;
      }

      window#waybar {
        background: transparent;
        color: ${h c.foreground};
      }

      /* Die drei Inseln */
      .modules-left, .modules-center, .modules-right {
        background: alpha(${h c.background}, 0.72);
        border: 1px solid alpha(${h c.overlay}, 0.7);
        border-radius: 14px;
        padding: 0 6px;
      }

      tooltip {
        background: alpha(${h c.background}, 0.95);
        border: 1px solid ${h c.accent};
        border-radius: 12px;
      }
      tooltip label { color: ${h c.foreground}; }

      #workspaces { margin: 4px 0; }
      #workspaces button {
        padding: 0 6px;
        margin: 0 2px;
        color: ${h c.dim};
        background: transparent;
        border-radius: 10px;
        transition: all 0.3s cubic-bezier(0.05, 0.9, 0.1, 1.0);
      }
      #workspaces button.persistent { color: ${h c.dim}; }
      #workspaces button:not(.empty) { color: ${h c.muted}; }
      #workspaces button:hover {
        color: ${h c.foreground};
        background: alpha(${h c.accent}, 0.2);
        box-shadow: none;
      }
      #workspaces button.active {
        color: ${h c.background};
        background: linear-gradient(90deg, ${h c.accent}, ${h c.accentAlt});
        padding: 0 16px;
      }
      #workspaces button.urgent {
        color: ${h c.background};
        background: ${h c.urgent};
      }

      #window, #clock, #custom-weather, #custom-mullvad, #network, #pulseaudio, #tray, #custom-power {
        padding: 0 10px;
        margin: 4px 0;
        border-radius: 10px;
      }
      #window { color: ${h c.muted}; }
      #clock { font-weight: bold; }

      /* CPU, RAM, Platte: eine Kapsel, innen enger */
      #system {
        margin: 4px 2px;
        padding: 0 4px;
        border-radius: 10px;
        background: alpha(${h c.surface}, 0.8);
      }
      #cpu, #memory, #disk {
        padding: 0 6px;
        border-radius: 8px;
        color: ${h c.success};
      }

      #clock                      { color: ${h c.warning}; }
      #custom-weather             { color: ${h c.success}; }
      #network                    { color: ${h c.accentAlt}; }
      #network.disconnected       { color: ${h c.urgent}; }
      #pulseaudio                 { color: ${h c.accent}; }
      #pulseaudio.muted           { color: ${h c.dim}; }
      #cpu.warning, #memory.warning, #disk.warning    { color: ${h c.warning}; }
      #cpu.critical, #memory.critical, #disk.critical { color: ${h c.urgent}; }
      #custom-mullvad.connected   { color: ${h c.success}; }
      #custom-mullvad.connecting  { color: ${h c.warning}; }
      #custom-mullvad.disconnected { color: ${h c.urgent}; }
      #custom-power                { color: ${h c.urgent}; padding-right: 14px; }
      #custom-power:hover          { background: alpha(${h c.urgent}, 0.2); }
      #network:hover, #pulseaudio:hover, #custom-mullvad:hover, #clock:hover, #disk:hover {
        background: alpha(${h c.accent}, 0.15);
      }
    '';
  };
}
