# Statusleiste (Waybar) in Gogh-Farben
{ pkgs, palette, ... }:
let
  c = palette;
  h = hex: "#${hex}";

  # Nerd-Font-Symbol aus Codepoint (z. B. nf "f023" = Schloss)
  nf = code: builtins.fromJSON ''"\u${code}"'';

  mullvadStatus = pkgs.writeShellScript "waybar-mullvad" ''
    s=$(mullvad status 2>/dev/null | head -n1)
    case "$s" in
      Connected*)  cls=connected;    txt="${nf "f023"} VPN" ;;
      Connecting*) cls=connecting;   txt="${nf "f023"} …" ;;
      *)           cls=disconnected; txt="${nf "f09c"} VPN aus" ;;
    esac
    printf '{"text":"%s","class":"%s","tooltip":"%s"}\n' "$txt" "$cls" "''${s:-Mullvad-Dienst nicht erreichbar}"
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
      modules-center = [ "clock" ];
      modules-right = [
        "custom/mullvad"
        "network"
        "pulseaudio"
        "cpu"
        "memory"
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

      "custom/mullvad" = {
        exec = "${mullvadStatus}";
        return-type = "json";
        interval = 5;
        on-click = "mullvad-vpn";
      };

      network = {
        format-ethernet = "${nf "f0e8"}  {ipaddr}";
        format-wifi = "${nf "f1eb"}  {essid}";
        format-disconnected = "${nf "f071"}  offline";
        tooltip-format = "{ifname}: {ipaddr}/{cidr}";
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

      cpu = {
        format = "${nf "f2db"}  {usage}%";
        interval = 5;
      };

      memory = {
        format = "RAM {percentage}%";
        interval = 5;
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
        color: ${h c.overlay};
        background: transparent;
        border-radius: 10px;
        transition: all 0.3s cubic-bezier(0.05, 0.9, 0.1, 1.0);
      }
      #workspaces button.persistent { color: ${h c.overlay}; }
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

      #window, #clock, #custom-mullvad, #network, #pulseaudio, #cpu, #memory, #tray, #custom-power {
        padding: 0 10px;
        margin: 4px 0;
        border-radius: 10px;
      }
      #window { color: ${h c.muted}; }
      #clock { font-weight: bold; }

      #clock                      { color: ${h c.warning}; }
      #network                    { color: ${h c.accentAlt}; }
      #network.disconnected       { color: ${h c.urgent}; }
      #pulseaudio                 { color: ${h c.bright.magenta}; }
      #pulseaudio.muted           { color: ${h c.overlay}; }
      #cpu                        { color: ${h c.success}; }
      #memory                     { color: ${h c.accent}; }
      #custom-mullvad.connected   { color: ${h c.success}; }
      #custom-mullvad.connecting  { color: ${h c.warning}; }
      #custom-mullvad.disconnected { color: ${h c.urgent}; }
      #custom-power                { color: ${h c.urgent}; padding-right: 14px; }
      #custom-power:hover          { background: alpha(${h c.urgent}, 0.2); }
      #network:hover, #pulseaudio:hover, #custom-mullvad:hover, #clock:hover {
        background: alpha(${h c.accent}, 0.15);
      }
    '';
  };
}
