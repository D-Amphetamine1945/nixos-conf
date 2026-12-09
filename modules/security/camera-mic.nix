# Kamera und Mikrofon an/aus: Kacheln im Kontrollzentrum (Zahnrad in der Waybar, Super + A,
# home/kontrollzentrum) oder im Terminal mit `kamera an|aus` und `mikrofon an|aus`.
#
# Kamera, hart: Aus heißt, USBGuard sperrt jede Webcam (USB-Gerät mit Video-Schnittstelle) als
#   Ganzes, samt eingebautem Mikrofon. Für den Kernel ist sie dann nicht mehr da. Ausschalten
#   geht ohne Passwort, Einschalten fragt danach (Polkit). So kann Schadcode unter deinem
#   Benutzer die Kamera nicht unbemerkt einschalten. Nach jedem Start aus.
# Mikrofon, weich: Aus heißt, alle Eingänge in PipeWire stumm, auch später angesteckte (ein
#   Hintergrunddienst hält sie stumm). Ein Programm unter deinem Benutzer könnte das aufheben.
#   Ein Mikrofon am Onboard-Sound lässt sich nicht hart abschalten, ohne auch den Ton
#   abzuschalten. Hart aus: USB-Mikrofon abziehen.
# Bedienung: README → Kamera & Mikrofon
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  cfg = config.my.cameraMic;
  stateDir = "/run/camera-mic"; # Kamera-Zustand: schreibt root, lesen dürfen alle

  # ── Kamera (läuft als root) ───────────────────────────────────────────────────
  cameraSwitch = pkgs.writeShellScript "camera-switch" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.gnused
        config.services.usbguard.package
      ]
    }
    umask 022
    mkdir -p ${stateDir}
    state=${stateDir}/camera
    # Hashes der Geräte, die DIESES Skript gesperrt hat. Nur die gibt `on` wieder frei:
    # Was USBGuard selbst blockiert (unbekannte Geräte, README → USBGuard), bleibt gesperrt.
    blocked=${stateDir}/blocked

    # USBGuard nimmt erst kurz nach dem Start Befehle an
    for _ in $(seq 20); do
      usbguard list-devices >/dev/null 2>&1 && break
      sleep 0.5
    done

    # Kameras = USB-Geräte mit einer Video-Schnittstelle (Klasse 0e). $1 = allow oder block.
    # Ausgabe pro Gerät: Nummer und Hash (bleibt gleich, auch wenn USBGuard neu startet)
    cams() {
      usbguard list-devices |
        grep -E "^[0-9]+: $1 .* with-interface (\{ ([0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2} )*)?0e:" |
        sed -E 's/^([0-9]+): .* hash "([^"]+)".*/\1 \2/'
    }

    block() {
      cams allow | while read -r id hash; do
        usbguard block-device "$id" && echo "$hash" >> "$blocked"
      done
    }

    case "$1" in
      off)
        echo off > "$state"
        block
        ;;
      on)
        echo on > "$state"
        cams block | while read -r id hash; do
          if grep -qxF "$hash" "$blocked" 2>/dev/null; then
            usbguard allow-device "$id"
          fi
        done
        rm -f "$blocked"
        ;;
      enforce)
        # Beim Booten, nach einem Neustart von USBGuard (der gibt alle steckenden Geräte
        # wieder frei) und beim Einstecken einer Kamera
        [ -s "$state" ] || echo ${if cfg.cameraOffAtBoot then "off" else "on"} > "$state"
        if [ "$(cat "$state")" = off ]; then
          # Ein eben eingestecktes Gerät kennt USBGuard evtl. noch nicht: kurz nachfassen
          for _ in 1 2 3; do
            block
            sleep 1
          done
        fi
        ;;
      *)
        echo "Benutzung: $0 on|off|enforce" >&2
        exit 2
        ;;
    esac
  '';

  # ── Mikrofon (läuft als dein Benutzer) ────────────────────────────────────────
  micPath = lib.makeBinPath [
    pkgs.coreutils
    pkgs.gawk
    pkgs.gnugrep
    pkgs.pulseaudio # pactl (spricht mit PipeWire)
  ];
  micLib = ''
    export PATH=${micPath}:$PATH
    export LC_ALL=C # pactl übersetzt sonst seine Ausgaben
    micState=$XDG_RUNTIME_DIR/camera-mic/mic
    mkdir -p "$XDG_RUNTIME_DIR/camera-mic"

    # Alle Eingänge außer den Monitoren (die liefern den Ton der Ausgänge, z. B. für OBS)
    sources() { pactl list short sources | awk '$2 !~ /\.monitor$/ { print $2 }'; }

    # Nur stummschalten, was noch nicht stumm ist: Jede Änderung löst ein Ereignis aus, auf
    # das mic-guard reagiert. So entsteht keine Schleife.
    muteAll() {
      [ "$(cat "$micState" 2>/dev/null)" = off ] || return 0
      for s in $(sources); do
        pactl get-source-mute "$s" | grep -q yes || pactl set-source-mute "$s" 1
      done
    }
  '';

  # Hält alle Eingänge stumm, solange das Mikrofon aus ist, auch neu angesteckte
  micGuard = pkgs.writeShellScript "mic-guard" ''
    ${micLib}
    [ -s "$micState" ] || echo ${if cfg.micOffAtLogin then "off" else "on"} > "$micState"
    muteAll
    pactl subscribe | while read -r line; do
      case "$line" in
        *" on source #"* | *" on server"*) muteAll ;;
      esac
    done
  '';

  # Waybar sofort neu zeichnen lassen (Zahnrad, custom/kontrollzentrum: signal = 9)
  refreshWaybar = "${config.systemd.package}/bin/systemctl --user kill --signal=SIGRTMIN+9 --kill-whom=main waybar.service 2>/dev/null || true";

  kamera = pkgs.writeShellScriptBin "kamera" ''
    export PATH=${
      lib.makeBinPath [
        config.systemd.package
        pkgs.libnotify
      ]
    }:$PATH
    case "$1" in
      an | on) unit=camera-on ;;
      aus | off) unit=camera-off ;;
      *)
        echo "Benutzung: kamera an|aus" >&2
        exit 2
        ;;
    esac
    # Einschalten fragt nach dem Passwort (Polkit-Dialog)
    if ! systemctl start "$unit.service"; then
      notify-send -a Kamera "Kamera unverändert" "Abgebrochen oder fehlgeschlagen"
    fi
    ${refreshWaybar}
  '';

  mikrofon = pkgs.writeShellScriptBin "mikrofon" ''
    ${micLib}
    case "$1" in
      an | on)
        echo on > "$micState"
        for s in $(sources); do pactl set-source-mute "$s" 0; done
        ;;
      aus | off)
        echo off > "$micState"
        muteAll
        ;;
      *)
        echo "Benutzung: mikrofon an|aus" >&2
        exit 2
        ;;
    esac
    ${refreshWaybar}
  '';

  # ── Zustand fürs Kontrollzentrum und das Zahnrad in der Waybar ────────────────
  status = pkgs.writeShellScriptBin "camera-mic-status" ''
    ${micLib}
    export PATH=${
      lib.makeBinPath [
        pkgs.jq
        pkgs.procps
        pkgs.psmisc
        pkgs.gnused
      ]
    }:$PATH

    cam=$(cat ${stateDir}/camera 2>/dev/null || echo on)
    mic=$(cat "$micState" 2>/dev/null || echo on)
    micMuted=no
    pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null | grep -q yes && micMuted=yes

    # Wer nutzt gerade die Kamera? (PipeWire selbst zählt nicht, es reicht nur weiter)
    # (fuser hängt je nach Zugriff Buchstaben an, z. B. 1234m: nur die Ziffern behalten)
    camUsers=$(
      pids=$(fuser /dev/video* 2>/dev/null | tr -cs '0-9' ',' | sed 's/^,*//; s/,*$//')
      [ -n "$pids" ] && ps -o comm= -p "$pids" |
        sed 's/^\.//; s/-wrapped$//' | grep -vxE 'pipewire|wireplumber' | sort -u | paste -sd, -
    )
    # … und das Mikrofon? Aufnahmen (source-outputs), die nicht an einem Monitor hängen
    monitors=" $(pactl list short sources | awk '$2 ~ /\.monitor$/ { printf "%s ", $1 }')"
    micUsers=$(
      pactl list source-outputs | awk -v mon="$monitors" '
        function flush() { if (src != "" && index(mon, " " src " ") == 0) print app }
        /^Source Output #/ { flush(); src = ""; app = "?" }
        /^[ \t]+Source: / { src = $2 }
        /application\.name = / { sub(/.*application\.name = "/, ""); sub(/"$/, ""); app = $0 }
        END { flush() }' | sort -u | paste -sd, -
    )

    # Nur Text, keine Symbole: Wegen LC_ALL=C (micLib) gäbe bash $'\U…' wörtlich aus.
    # Symbole setzt das Kontrollzentrum (home/kontrollzentrum).
    if [ "$cam" = off ]; then
      camText="aus (gesperrt)"
    else
      camText="an"
    fi
    if [ "$mic" = off ]; then
      micText="aus (stumm gehalten)"
    elif [ "$micMuted" = yes ]; then
      micText="stumm"
    else
      micText="an"
    fi

    tip="Kamera: $camText
    Mikrofon: $micText"
    if [ -n "$camUsers$micUsers" ]; then
      tip="$tip
    "
    fi
    [ -n "$camUsers" ] && tip="$tip
    Kamera in Benutzung: $camUsers"
    [ -n "$micUsers" ] && tip="$tip
    Mikrofon in Benutzung: $micUsers"

    if [ -n "$camUsers" ] || { [ -n "$micUsers" ] && [ "$mic" != off ] && [ "$micMuted" = no ]; }; then
      class=live
    elif [ "$cam" = off ] && [ "$mic" = off ]; then
      class=off
    else
      class=on
    fi

    # text/tooltip/class: Waybar-Format. Die übrigen Felder liest das Kontrollzentrum.
    if [ "$mic" = off ]; then
      micState=off
    elif [ "$micMuted" = yes ]; then
      micState=muted
    else
      micState=on
    fi
    jq -cn --arg tooltip "$tip" --arg class "$class" \
      --arg camera "$cam" --arg microphone "$micState" \
      --arg cameraUsers "$camUsers" --arg microphoneUsers "$micUsers" \
      '{text: "", tooltip: $tooltip, class: $class, camera: $camera, microphone: $microphone,
        cameraUsers: $cameraUsers, microphoneUsers: $microphoneUsers}'
  '';
in
{
  options.my.cameraMic = {
    enable = lib.mkEnableOption "Kamera- und Mikrofon-Schalter im Kontrollzentrum (Kamera hart über USBGuard, Mikrofon über PipeWire)" // {
      default = true;
    };
    cameraOffAtBoot = lib.mkEnableOption "Kamera nach jedem Start gesperrt" // {
      default = true;
    };
    micOffAtLogin = lib.mkEnableOption "Mikrofon nach jedem Anmelden stumm";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.usbguard.enable;
        message = "my.cameraMic braucht USBGuard (modules/security/usbguard.nix).";
      }
    ];

    environment.systemPackages = [
      kamera
      mikrofon
      status
    ];

    systemd.tmpfiles.rules = [ "d ${stateDir} 0755 root root -" ];

    # ── Kamera ──────────────────────────────────────────────────────────
    systemd.services = {
      # Zustand durchsetzen: beim Booten, bei jedem (Neu-)Start von USBGuard (PartOf) und
      # beim Einstecken einer Kamera (udev unten)
      camera-enforce = {
        description = "Kamera: Zustand (an/aus) durchsetzen";
        wantedBy = [ "usbguard.service" ];
        after = [ "usbguard.service" ];
        partOf = [ "usbguard.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${cameraSwitch} enforce";
        };
      };
      camera-on = {
        description = "Kamera einschalten";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${cameraSwitch} on";
        };
      };
      camera-off = {
        description = "Kamera ausschalten";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${cameraSwitch} off";
        };
      };
    };

    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ENV{ID_USB_INTERFACES}=="*:0e*", RUN+="${config.systemd.package}/bin/systemctl --no-block restart camera-enforce.service"
    '';

    # Ausschalten ohne Passwort, Einschalten nur mit (jedes Mal)
    security.polkit.extraConfig = ''
      polkit.addRule(function (action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
            action.lookup("verb") == "start" &&
            subject.user == "${username}") {
          if (action.lookup("unit") == "camera-off.service") {
            return polkit.Result.YES;
          }
          if (action.lookup("unit") == "camera-on.service") {
            return polkit.Result.AUTH_ADMIN;
          }
        }
      });
    '';

    # ── Mikrofon ────────────────────────────────────────────────────────
    systemd.user.services.mic-guard = {
      description = "Mikrofon stumm halten, solange es ausgeschaltet ist";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [
        "graphical-session.target"
        "pipewire-pulse.service"
      ];
      serviceConfig = {
        ExecStart = micGuard;
        # pactl subscribe endet, wenn PipeWire neu startet
        Restart = "always";
        RestartSec = 3;
      };
    };
  };
}
