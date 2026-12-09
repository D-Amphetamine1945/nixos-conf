# Kontrollzentrum: Zahnrad rechts in der Waybar oder Super + A. Klappt bündig unter der Leiste
# ein Menü auf, im selben Glas wie die Leiste:
#   Kacheln   Kamera, Mikrofon, VPN, Nicht stören (Rechtsklick: VPN-App bzw. Ton-Mixer)
#   Regler    Lautstärke, Mikrofon-Pegel, Wärme des Nachtlichts (Klick aufs Symbol: stumm/aus)
#   Schalter  Nachtlicht, wach bleiben, VPN-Sperre (Lockdown)
#   Medien    was gerade läuft, nur solange etwas läuft
#   Aktionen  Screenshot, Zwischenablage leeren, Monitore, Ton, Netzwerk
#   Kopf      Einstellungen (Super + I), Sperren, Power-Menü
# Ein Klick daneben, aufs Zahnrad oder Super + A schließt es wieder.
#
# Oberfläche: eww, Widgets (yuck) und Aussehen (GTK-CSS wie die Waybar) stehen unten und landen
# in ~/.config/kontrollzentrum. Zustand und Befehle: kontrollzentrum.sh.
# Neuer Schalter: in kontrollzentrum.sh unter status() den Zustand und unter schalter() die
# Aktion ergänzen, hier ein (schalter …) in die Karte.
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
  h = hex: "#${hex}";
  a = hex: alpha: "alpha(#${hex}, ${alpha})";

  # Nerd-Font-Symbol aus Codepoint, wie in home/waybar.nix (fünfstellig: Surrogatpaar für JSON)
  nf =
    code:
    let
      n = (builtins.fromTOML "v = 0x${code}").v;
      hi = lib.toHexString (55296 + (n - 65536) / 1024);
      lo = lib.toHexString (56320 + lib.mod (n - 65536) 1024);
    in
    builtins.fromJSON (if n < 65536 then ''"\u${code}"'' else ''"\u${hi}\u${lo}"'');

  # Nachtlicht-Zeiten aus dem hyprsunset-Profil (home/hyprland/default.nix)
  profil = config.services.hyprsunset.settings.profile;
  nacht = lib.findFirst (p: p ? temperature) {
    time = "20:00";
    temperature = 4500;
  } profil;
  tag = lib.findFirst (p: p.identity or false) { time = "7:00"; } profil;
  hhmm = p: toString (lib.toIntBase10 (lib.replaceStrings [ ":" ] [ "" ] p.time)); # "7:00" → "700"

  skript = pkgs.writeShellScriptBin "kontrollzentrum" (
    builtins.replaceStrings
      [ "@path@" "@eww@" "@nachtVon@" "@nachtBis@" "@nachtWaerme@" ]
      [
        (lib.makeBinPath [
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.gnused
          pkgs.gawk
          pkgs.jq
          pkgs.util-linux # setsid
          pkgs.wireplumber # wpctl
          pkgs.playerctl
          pkgs.libnotify
          pkgs.grim # dasselbe Paket wie in den Hyprland-Berechtigungen
          pkgs.slurp
          pkgs.wl-clipboard
          config.services.mako.package # makoctl
          osConfig.systemd.package # systemctl, systemd-run, systemd-inhibit, loginctl
          osConfig.services.mullvad-vpn.package
          osConfig.programs.hyprland.package # hyprctl
        ])
        (lib.getExe pkgs.eww)
        (hhmm nacht)
        (hhmm tag)
        (toString nacht.temperature)
      ]
      (builtins.readFile ./kontrollzentrum.sh)
  );
  kz = "${skript}/bin/kontrollzentrum";

  # ── Widgets ─────────────────────────────────────────────────────────
  # Zustand: kz (JSON aus `kontrollzentrum status`), alle 2 s, solange das Menü offen ist.
  # Ausdrücke in {…}; Text wird mit + verbunden (kein ''${…} von eww, das wäre auch Nix).
  yuck = pkgs.writeText "kontrollzentrum.yuck" ''
    ;; Kontrollzentrum – erzeugt aus home/kontrollzentrum/default.nix, dort ändern.

    (defvar kz-offen false)
    (defpoll kz :interval "2s" :run-while kz-offen :initial "{}" "${kz} status")

    ;; ── Fenster ───────────────────────────────────────────────────────
    ;; Rechts oben, ohne eigene Sperrzone: Hyprland legt es unter die der Waybar, also bündig
    ;; an ihren unteren Rand.
    (defwindow kontrollzentrum
      :geometry (geometry :x "0px" :y "0px" :width "392px" :anchor "top right")
      :stacking "overlay"
      :exclusive false
      :focusable "none"
      :namespace "kontrollzentrum"
      (panel))

    ;; Unsichtbar über dem Rest des Bildschirms, unter dem Menü: ein Klick daneben schließt es
    (defwindow kontrollzentrum-schliessen
      :geometry (geometry :x "0px" :y "0px" :width "100%" :height "100%" :anchor "top left")
      :stacking "fg"
      :exclusive false
      :focusable "none"
      :namespace "kontrollzentrum-schliessen"
      (eventbox :timeout "2s" :onclick "${kz} zu" :onrightclick "${kz} zu" :onmiddleclick "${kz} zu"
        (box :hexpand true :vexpand true)))

    ;; ── Bausteine ─────────────────────────────────────────────────────
    ;; Kachel: Symbol, Name, Zustand. zustand: an, aus, live (in Benutzung), wartet, alarm
    (defwidget kachel [symbol titel info zustand befehl rechtsklick]
      (button :class {"kachel " + zustand} :onclick befehl :onrightclick rechtsklick
        (box :space-evenly false :spacing 12
          (label :class "kachel-symbol" :text symbol)
          (box :orientation "v" :space-evenly false :valign "center"
            (label :class "kachel-titel" :halign "start" :text titel)
            (label :class "kachel-info" :halign "start" :limit-width 15 :text info)))))

    ;; Regler: Symbol (Klick: klick), Schieber 0–100 (befehl, {} = Wert), Anzeige rechts.
    ;; max 101: GTK erreicht sonst nur 99.
    (defwidget regler [symbol klick wert anzeige befehl aktiv]
      (box :class {"regler" + (aktiv ? "" : " inaktiv")} :space-evenly false :spacing 8
        (button :class "regler-symbol" :onclick klick
          (label :text symbol))
        (scale :class "regler-skala" :hexpand true :min 0 :max 101 :round-digits 0
               :value wert :onchange befehl :timeout "1s")
        (label :class "regler-wert" :xalign 1 :text anzeige)))

    ;; Schalterzeile: Symbol, Name, Erklärung, Schalter rechts. warnung: gelb hervorheben
    (defwidget schalter [symbol titel info an warnung befehl]
      (button :class {"zeile" + (an ? " an" : "") + (warnung ? " warnung" : "")} :onclick befehl
        (box :space-evenly false :spacing 12
          (label :class "zeile-symbol" :text symbol)
          (box :orientation "v" :space-evenly false :hexpand true :valign "center"
            (label :class "zeile-titel" :halign "start" :text titel)
            (label :class "zeile-info" :halign "start" :limit-width 32 :text info))
          (box :class "schalter" :valign "center" :space-evenly false
            (box :class "knopf" :halign "start")))))

    (defwidget aktion [symbol titel tipp befehl]
      (button :class "aktion" :tooltip tipp :onclick befehl
        (box :orientation "v" :space-evenly false :spacing 4
          (label :class "aktion-symbol" :text symbol)
          (label :class "aktion-titel" :text titel))))

    (defwidget rund [symbol tipp befehl klasse]
      (button :class {"rund " + klasse} :tooltip tipp :onclick befehl
        (label :text symbol)))

    ;; ── Menü ──────────────────────────────────────────────────────────
    (defwidget panel []
      (box :class "kz" :orientation "v" :space-evenly false :spacing 12
        (kopf)
        (box :orientation "v" :space-evenly false :spacing 8
          (box :visible {kz.cammic} :spacing 8 :space-evenly true
            (kachel :symbol {kz.kamera.zustand == "aus" ? "${nf "f0568"}" : "${nf "f0567"}"}
                    :titel "Kamera" :info {kz.kamera.info} :zustand {kz.kamera.zustand}
                    :befehl "${kz} schalter kamera" :rechtsklick "")
            (kachel :symbol {kz.mikrofon.zustand == "aus" ? "${nf "f036d"}" : "${nf "f036c"}"}
                    :titel "Mikrofon" :info {kz.mikrofon.info} :zustand {kz.mikrofon.zustand}
                    :befehl "${kz} schalter mikrofon" :rechtsklick "${kz} aktion ton"))
          (box :spacing 8 :space-evenly true
            (kachel :symbol {kz.vpn.zustand == "alarm" ? "${nf "f09c"}" : "${nf "f023"}"}
                    :titel "VPN" :info {kz.vpn.info} :zustand {kz.vpn.zustand}
                    :befehl "${kz} schalter vpn" :rechtsklick "${kz} aktion vpn-app")
            (kachel :symbol {kz.ruhe ? "${nf "f1f6"}" : "${nf "f0f3"}"}
                    :titel "Nicht stören" :info {kz.ruhe ? "Hinweise stumm" : "aus"}
                    :zustand {kz.ruhe ? "an" : "aus"}
                    :befehl "${kz} schalter ruhe" :rechtsklick "")))

        (box :class "karte" :orientation "v" :space-evenly false :spacing 4
          (regler :symbol {kz.lautStumm ? "${nf "f0581"}" : "${nf "f057e"}"}
                  :klick "${kz} aktion stumm"
                  :wert {kz.laut} :anzeige {kz.lautStumm ? "stumm" : kz.laut + " %"}
                  :befehl "${kz} regler laut {}" :aktiv {!kz.lautStumm})
          (regler :symbol {kz.mikroStumm ? "${nf "f036d"}" : "${nf "f036c"}"}
                  :klick {kz.cammic ? "${kz} schalter mikrofon" : "${kz} aktion mikro-stumm"}
                  :wert {kz.mikro} :anzeige {kz.mikroStumm ? "stumm" : kz.mikro + " %"}
                  :befehl "${kz} regler mikro {}" :aktiv {!kz.mikroStumm})
          (regler :symbol "${nf "f2c9"}" :klick "${kz} schalter nachtlicht"
                  :wert {kz.waerme} :anzeige {kz.kelvin + " K"}
                  :befehl "${kz} regler waerme {}" :aktiv {kz.nacht}))

        (box :class "karte" :orientation "v" :space-evenly false :spacing 2
          (schalter :symbol "${nf "f0594"}" :titel "Nachtlicht"
                    :info "automatisch ${nacht.time}–${tag.time} Uhr"
                    :an {kz.nacht} :warnung false :befehl "${kz} schalter nachtlicht")
          (schalter :symbol "${nf "f0f4"}" :titel "Wach bleiben"
                    :info {kz.wach ? "sperrt nicht, schaltet nicht ab" : "sperrt bei Inaktivität"}
                    :an {kz.wach} :warnung {kz.wach} :befehl "${kz} schalter wach")
          (schalter :symbol "${nf "f132"}" :titel "VPN-Sperre"
                    :info {kz.sperre ? "ohne VPN kein Internet" : "ohne VPN offen im Netz"}
                    :an {kz.sperre} :warnung {!kz.sperre} :befehl "${kz} schalter sperre"))

        (medien)

        (box :class "aktionen" :spacing 8 :space-evenly true
          (aktion :symbol "${nf "f0c4"}" :titel "Screenshot" :befehl "${kz} aktion ausschnitt"
                  :tipp "Bereich auswählen, landet in der Zwischenablage (auch: Druck)")
          (aktion :symbol "${nf "f12d"}" :titel "Ablage" :befehl "${kz} aktion ablage"
                  :tipp "Zwischenablage leeren, z. B. nach einem kopierten Passwort")
          (aktion :symbol "${nf "f108"}" :titel "Monitore" :befehl "${kz} aktion bildschirme"
                  :tipp "Bildschirme anordnen, Auflösung (nwg-displays)")
          (aktion :symbol "${nf "f1de"}" :titel "Ton" :befehl "${kz} aktion ton"
                  :tipp "Lautstärke pro App, Ein- und Ausgänge (pwvucontrol)")
          (aktion :symbol "${nf "f1eb"}" :titel "Netzwerk" :befehl "${kz} aktion netzwerk"
                  :tipp "WLAN und Verbindungen"))))

    (defwidget kopf []
      (box :class "kopf" :space-evenly false :spacing 12
        (label :class "kopf-symbol" :text "${nf "f007"}")
        (box :orientation "v" :space-evenly false :hexpand true :valign "center"
          (label :class "kopf-titel" :halign "start" :limit-width 22 :text {kz.user + "@" + kz.host})
          (label :class "kopf-info" :halign "start" :text {"läuft seit " + kz.laufzeit}))
        (box :space-evenly false :spacing 6 :valign "center"
          (rund :symbol "${nf "f085"}" :tipp "Einstellungen (Super + I)" :klasse ""
                :befehl "${kz} aktion einstellungen")
          (rund :symbol "${nf "f023"}" :tipp "Sperren (Super + L)" :klasse ""
                :befehl "${kz} aktion sperren")
          (rund :symbol "${nf "f011"}" :tipp "Ausschalten, Neustart … (Super + Escape)"
                :klasse "power" :befehl "${kz} aktion power"))))

    (defwidget medien []
      (box :class "medien" :visible {kz.medien.da} :space-evenly false :spacing 12
        (label :class "medien-symbol" :text "${nf "f001"}")
        (box :orientation "v" :space-evenly false :hexpand true :valign "center"
          (label :class "medien-titel" :halign "start" :limit-width 22 :text {kz.medien.titel})
          (label :class "medien-info" :halign "start" :limit-width 26
                 :visible {kz.medien.kuenstler != ""} :text {kz.medien.kuenstler}))
        (box :space-evenly false :spacing 4 :valign "center"
          (button :class "medien-knopf" :onclick "${kz} aktion zurueck"
            (label :text "${nf "f048"}"))
          (button :class "medien-knopf gross" :onclick "${kz} aktion pause"
            (label :text {kz.medien.spielt ? "${nf "f04c"}" : "${nf "f04b"}"}))
          (button :class "medien-knopf" :onclick "${kz} aktion weiter"
            (label :text "${nf "f051"}")))))
  '';

  # ── Aussehen ────────────────────────────────────────────────────────
  # GTK-CSS wie die Waybar: dasselbe Glas, dieselben Kanten, Akzent wie der aktive Workspace
  css = pkgs.writeText "kontrollzentrum.css" ''
    /* Kontrollzentrum – erzeugt aus home/kontrollzentrum/default.nix, dort ändern */
    * {
      all: unset;
      font-family: "JetBrainsMono Nerd Font", "Noto Sans", sans-serif;
      font-size: 13px;
    }
    window { background-color: transparent; }

    tooltip {
      background: ${a c.background "0.85"};
      border: 1px solid ${a c.accent "0.6"};
      border-radius: 4px;
      padding: 6px 10px;
    }
    tooltip label { color: ${h c.foreground}; }

    /* Das Menü: hängt bündig unter der Leiste, Glas wie sie, nur unten links gerundet.
       Hyprland macht den Hintergrund unscharf (Layer-Regel in hyprland.lua). */
    .kz {
      padding: 14px 14px 16px;
      color: ${h c.foreground};
      background: ${a c.background "0.55"};
      border-left: 1px solid ${a c.foreground "0.08"};
      border-bottom: 1px solid ${a c.foreground "0.08"};
      border-radius: 0 0 0 12px;
    }

    /* ── Kopf ── */
    .kopf { padding: 0 2px 2px; }
    .kopf-symbol {
      min-width: 38px;
      min-height: 38px;
      border-radius: 19px;
      font-size: 17px;
      color: ${h c.background};
      background: linear-gradient(135deg, ${h c.accent}, ${h c.accentAlt});
    }
    .kopf-titel { font-weight: bold; }
    .kopf-info { font-size: 11px; color: ${h c.muted}; }

    .rund {
      min-width: 32px;
      min-height: 32px;
      border-radius: 16px;
      color: ${h c.muted};
      background: ${a c.surface "0.5"};
      border: 1px solid ${a c.foreground "0.06"};
      transition: all 200ms ease;
    }
    .rund:hover { color: ${h c.accent}; background: ${a c.accent "0.18"}; }
    .rund.power:hover { color: ${h c.background}; background: ${a c.urgent "0.85"}; }

    /* ── Kacheln ── */
    .kachel {
      padding: 10px 12px;
      border-radius: 8px;
      background: ${a c.surface "0.5"};
      border: 1px solid ${a c.foreground "0.06"};
      transition: all 300ms cubic-bezier(0.05, 0.9, 0.1, 1.0);
    }
    .kachel:hover { background: ${a c.accent "0.12"}; border-color: ${a c.accent "0.3"}; }
    .kachel:active { background: ${a c.accent "0.22"}; }
    .kachel-symbol {
      min-width: 34px;
      min-height: 34px;
      border-radius: 17px;
      font-size: 15px;
      color: ${h c.muted};
      background: ${a c.foreground "0.08"};
      transition: all 300ms cubic-bezier(0.05, 0.9, 0.1, 1.0);
    }
    .kachel-titel { font-weight: bold; }
    .kachel-info { font-size: 11px; color: ${h c.dim}; }

    /* an: wie der aktive Workspace in der Leiste (Tönung von unten, Linie) */
    .kachel.an {
      background: linear-gradient(to top, ${a c.accent "0.28"}, ${a c.accent "0.06"});
      border-color: ${a c.accent "0.45"};
      box-shadow: inset 0 -2px ${h c.accent};
    }
    .kachel.an .kachel-symbol { color: ${h c.background}; background: ${h c.accent}; }
    .kachel.an .kachel-info { color: ${h c.muted}; }

    /* live: Kamera/Mikrofon gerade in Benutzung */
    @keyframes puls {
      from { box-shadow: 0 0 0 0 ${a c.urgent "0.55"}; }
      to   { box-shadow: 0 0 0 5px ${a c.urgent "0"}; }
    }
    .kachel.live {
      background: linear-gradient(to top, ${a c.urgent "0.3"}, ${a c.urgent "0.06"});
      border-color: ${a c.urgent "0.5"};
      box-shadow: inset 0 -2px ${h c.urgent};
    }
    .kachel.live .kachel-symbol {
      color: ${h c.background};
      background: ${h c.urgent};
      animation: puls 1.4s ease-out infinite;
    }
    .kachel.live .kachel-info { color: ${h c.urgent}; }

    .kachel.wartet .kachel-symbol { color: ${h c.background}; background: ${h c.warning}; }
    .kachel.wartet .kachel-info { color: ${h c.warning}; }
    .kachel.alarm .kachel-symbol { color: ${h c.urgent}; background: ${a c.urgent "0.2"}; }
    .kachel.alarm .kachel-info { color: ${h c.urgent}; }

    /* ── Karten (Regler, Schalter) wie die CPU/RAM-Kapsel der Leiste ── */
    .karte {
      padding: 8px 10px;
      border-radius: 8px;
      background: ${a c.surface "0.5"};
      border: 1px solid ${a c.foreground "0.06"};
    }

    /* Regler */
    .regler-symbol {
      min-width: 30px;
      min-height: 30px;
      border-radius: 15px;
      font-size: 15px;
      color: ${h c.accent};
      transition: all 200ms ease;
    }
    .regler-symbol:hover { background: ${a c.accent "0.15"}; }
    .regler-wert { min-width: 56px; font-size: 11px; color: ${h c.muted}; }

    .regler-skala trough {
      min-height: 6px;
      border-radius: 3px;
      background: ${a c.foreground "0.1"};
    }
    .regler-skala highlight {
      border-radius: 3px;
      background: linear-gradient(to right, ${h c.accent}, ${h c.accentAlt});
    }
    .regler-skala slider {
      min-width: 14px;
      min-height: 14px;
      margin: -4px 0;
      border-radius: 7px;
      background: ${h c.foreground};
      box-shadow: 0 1px 3px ${a "000000" "0.4"}, 0 0 0 0 ${a c.accent "0"};
      transition: box-shadow 200ms ease;
    }
    .regler-skala:hover slider {
      box-shadow: 0 1px 3px ${a "000000" "0.4"}, 0 0 0 4px ${a c.accent "0.25"};
    }
    /* stumm bzw. Nachtlicht aus: gedimmt */
    .regler.inaktiv .regler-symbol { color: ${h c.dim}; }
    .regler.inaktiv .regler-skala highlight { background: ${a c.foreground "0.25"}; }

    /* Schalterzeilen mit Kippschalter rechts */
    .zeile {
      padding: 6px 4px;
      border-radius: 6px;
      transition: background 200ms ease;
    }
    .zeile:hover { background: ${a c.foreground "0.05"}; }
    .zeile-symbol { min-width: 30px; font-size: 15px; color: ${h c.dim}; transition: color 200ms ease; }
    .zeile-info { font-size: 11px; color: ${h c.dim}; }
    .zeile.an .zeile-symbol { color: ${h c.accent}; }
    .zeile.warnung .zeile-symbol,
    .zeile.warnung .zeile-info { color: ${h c.warning}; }

    .schalter {
      min-width: 38px;
      min-height: 22px;
      border-radius: 11px;
      background: ${a c.foreground "0.12"};
      transition: all 300ms cubic-bezier(0.05, 0.9, 0.1, 1.0);
    }
    .knopf {
      min-width: 16px;
      min-height: 16px;
      margin: 3px;
      border-radius: 8px;
      background: ${h c.muted};
      transition: all 300ms cubic-bezier(0.05, 0.9, 0.1, 1.0);
    }
    .zeile.an .schalter { background: ${h c.accent}; }
    .zeile.an .knopf { margin-left: 19px; background: ${h c.background}; }
    .zeile.an.warnung .schalter { background: ${h c.warning}; }

    /* ── Medien ── */
    .medien {
      padding: 10px 12px;
      border-radius: 8px;
      background: linear-gradient(to right, ${a c.deep "0.35"}, ${a c.surface "0.5"});
      border: 1px solid ${a c.foreground "0.06"};
    }
    .medien-symbol {
      min-width: 34px;
      min-height: 34px;
      border-radius: 6px;
      font-size: 15px;
      color: ${h c.accentAlt};
      background: ${a c.accentAlt "0.18"};
    }
    .medien-titel { font-weight: bold; }
    .medien-info { font-size: 11px; color: ${h c.muted}; }
    .medien-knopf {
      min-width: 28px;
      min-height: 28px;
      border-radius: 14px;
      transition: all 200ms ease;
    }
    .medien-knopf:hover { color: ${h c.accent}; background: ${a c.accent "0.18"}; }
    .medien-knopf.gross { min-width: 32px; min-height: 32px; border-radius: 16px; color: ${h c.background}; background: ${h c.foreground}; }
    .medien-knopf.gross:hover { background: ${h c.accent}; }

    /* ── Aktionen ── */
    .aktion {
      padding: 10px 0 8px;
      border-radius: 8px;
      background: ${a c.surface "0.5"};
      border: 1px solid ${a c.foreground "0.06"};
      transition: all 200ms ease;
    }
    .aktion:hover { background: ${a c.accent "0.15"}; border-color: ${a c.accent "0.35"}; }
    .aktion:active { background: ${a c.accent "0.3"}; }
    .aktion-symbol { font-size: 16px; transition: color 200ms ease; }
    .aktion:hover .aktion-symbol { color: ${h c.accent}; }
    .aktion-titel { font-size: 10px; color: ${h c.muted}; }
  '';
in
{
  home.packages = [ skript ];

  xdg.configFile = {
    "kontrollzentrum/eww.yuck".source = yuck;
    "kontrollzentrum/eww.css".source = css;
  };

  # eww-Daemon: hält die Oberfläche bereit, damit das Menü sofort aufgeht
  systemd.user.services.kontrollzentrum = {
    Unit = {
      Description = "Kontrollzentrum (eww): Menü hinter dem Zahnrad in der Waybar";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      X-Restart-Triggers = [
        "${yuck}"
        "${css}"
      ];
    };
    Service = {
      ExecStartPre = "${pkgs.coreutils}/bin/rm -f %t/kontrollzentrum/offen";
      ExecStart = "${lib.getExe pkgs.eww} --config ${config.xdg.configHome}/kontrollzentrum daemon --no-daemonize";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
