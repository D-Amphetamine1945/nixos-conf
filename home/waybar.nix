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

    settings.main = {
      layer = "top";
      position = "top";
      height = 30;
      spacing = 4;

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
        background: alpha(${h c.background}, 0.92);
        color: ${h c.foreground};
        border-bottom: 2px solid ${h c.surface};
      }

      tooltip {
        background: ${h c.surface};
        border: 1px solid ${h c.accent};
        border-radius: 6px;
      }
      tooltip label { color: ${h c.foreground}; }

      #workspaces button {
        padding: 0 8px;
        color: ${h c.muted};
        background: transparent;
      }
      #workspaces button:hover {
        background: ${h c.surface};
        box-shadow: none;
      }
      #workspaces button.active {
        color: ${h c.background};
        background: ${h c.accent};
        border-radius: 6px;
      }
      #workspaces button.urgent {
        color: ${h c.background};
        background: ${h c.urgent};
        border-radius: 6px;
      }

      #window, #clock, #custom-mullvad, #network, #pulseaudio, #cpu, #memory, #tray, #custom-power {
        padding: 0 10px;
      }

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
      #custom-power:hover          { background: ${h c.surface}; }
    '';
  };
}
