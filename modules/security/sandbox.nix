# Sandbox für Vesktop und AyuGram
#
# Beide führen Code aus, den du nicht kontrollierst: Vesktop die Discord-Web-App und
# Vencord, AyuGram Telegram-Mini-Apps. Ein bösartiges Update (oder eine gekaperte
# Erweiterung) soll in der App eingesperrt bleiben und nicht an Signal, KeePassXC,
# SSH-/GPG-Schlüssel, Browser-Profile oder den Rest von ~ kommen.
#
# Aufbau (wie Flatpak, nur ohne Flatpak):
#   bubblewrap        eigene Namespaces für Dateisystem, Prozesse und IPC, ohne setuid-root.
#                     Sichtbar sind nur der Nix-Store, Grafik/Ton und das eigene Home der App:
#                     ~/.local/share/sandbox/<app>/home. Vom echten Home nur my.sandbox.folders.
#   xdg-dbus-proxy    Session-Bus nur gefiltert: Benachrichtigungen, Tray-Symbol, ausgewählte
#                     Portale (Dateiauswahl, Links, Bildschirmfreigabe …). Gesperrt sind u. a.
#                     der Schlüsselbund (Secret Service: dort liegen die Schlüssel von Signal und
#                     Element), systemd (könnte Befehle außerhalb starten), Autostart-Einträge
#                     und der Barrierefreiheits-Bus (liest den Inhalt aller Fenster).
#   Wayland-Kontext   Hyprland behandelt die App als Sandbox-Client: kein Abgreifen des
#                     Bildschirms, keine Zwischenablage im Hintergrund, keine virtuelle Tastatur
#                     (sandbox/wl-security-context.c). Bildschirmfreigabe geht über das Portal,
#                     mit Auswahl, was geteilt wird.
#   kein X11          ohne DISPLAY kann die App keine anderen Fenster und Tasten mitlesen
#   eigenes Netz      pasta verbindet die Sandbox nur mit dem Internet (über Mullvad wie
#                     bisher). Nicht erreichbar: Dienste auf localhost des Rechners (Docker,
#                     Entwicklungsserver …), Heimnetz und FRITZ!Box, VMs (sandbox/lan-block.nft).
#                     DNS geht an den Resolver des Rechners (DNS-over-TLS bzw. Mullvad).
#
# Was bleibt: Internet, Mikrofon/Ton (PipeWire), Grafikkarte, die freigegebenen Ordner.
# Webcam nur mit my.sandbox.camera.
# Dateien hochladen: aus ~/Downloads (bzw. my.sandbox.folders) oder per Zwischenablage.
#
# Zusätzlich holt sich Vesktop Vencord nicht mehr selbst aus dem Netz, sondern nimmt die
# Version aus nixpkgs (my.vesktop.systemVencord). AyuGram aus nixpkgs aktualisiert sich ohnehin
# nicht selbst. Neue Versionen kommen dann nur noch mit `update`.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.sandbox;

  # Legt den Wayland-Sicherheitskontext an (kleines C-Programm, baut in Sekunden)
  wlSecurityContext = pkgs.stdenv.mkDerivation {
    pname = "wl-security-context";
    version = "1";
    src = ./sandbox/wl-security-context.c;
    dontUnpack = true;
    strictDeps = true;
    nativeBuildInputs = [
      pkgs.pkg-config
      pkgs.wayland-scanner
    ];
    buildInputs = [ pkgs.wayland ];
    buildPhase = ''
      runHook preBuild
      xml=${pkgs.wayland-protocols}/share/wayland-protocols/staging/security-context/security-context-v1.xml
      wayland-scanner client-header "$xml" security-context-v1-client-protocol.h
      wayland-scanner private-code "$xml" security-context-v1-protocol.c
      $CC -O2 -Wall -I. -o wl-security-context "$src" security-context-v1-protocol.c \
        $(pkg-config --cflags --libs wayland-client)
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 wl-security-context $out/bin/wl-security-context
      runHook postInstall
    '';
  };

  # xdg-open in der Sandbox: Links über das Desktop-Portal öffnen, damit der Browser
  # draußen startet (mit deinem Profil) und nicht in der Sandbox
  xdgOpen = pkgs.writeShellScriptBin "xdg-open" ''
    uri=$1
    case $uri in
      /*) uri=file://$uri ;;
    esac
    exec ${lib.getBin pkgs.glib}/bin/gdbus call --session \
      --dest org.freedesktop.portal.Desktop \
      --object-path /org/freedesktop/portal/desktop \
      --method org.freedesktop.portal.OpenURI.OpenURI \
      "" "$uri" "{}" >/dev/null
  '';

  # ── Was die Apps über D-Bus dürfen ────────────────────────────────────────
  portal = "org.freedesktop.portal.Desktop";
  portalPath = "/org/freedesktop/portal/desktop";
  portalInterfaces = [
    "Settings" # helles/dunkles Design
    "FileChooser" # Dateiauswahl
    "OpenURI" # Links im Browser öffnen
    "ScreenCast" # Bildschirmfreigabe (mit Auswahldialog)
    "GlobalShortcuts" # Push-to-Talk
    "Inhibit" # Bildschirm bleibt während Anrufen an
    "Notification"
    "Email"
    "NetworkMonitor"
    "ProxyResolver"
    "MemoryMonitor"
    "PowerProfileMonitor"
  ]
  ++ lib.optional cfg.camera "Camera";
  # Bewusst nicht: Background (Autostart-Einträge = Befehl außerhalb der Sandbox),
  # Secret, Documents, RemoteDesktop, Trash, Print
  dbusRules = [
    "--call=${portal}=org.freedesktop.DBus.Properties.*@${portalPath}"
    "--call=${portal}=org.freedesktop.DBus.Introspectable.*@${portalPath}"
  ]
  ++ map (i: "--call=${portal}=org.freedesktop.portal.${i}.*@${portalPath}") portalInterfaces
  ++ [
    "--call=${portal}=*@${portalPath}/request/*" # Antworten auf Anfragen
    "--call=${portal}=*@${portalPath}/session/*" # z. B. Bildschirmfreigabe beenden
    "--broadcast=${portal}=*@${portalPath}/*"
    "--talk=org.freedesktop.Notifications"
    "--talk=org.kde.StatusNotifierWatcher" # Tray-Symbol in Waybar
    "--talk=org.freedesktop.ScreenSaver"
    "--own=org.kde.*" # das eigene Tray-Symbol (org.kde.StatusNotifierItem-…)
  ];

  # Paket mit Sandbox-Starter statt des Originalprogramms. Menüeinträge und D-Bus-
  # Aktivierung zeigen auf den Starter, damit die App nie ungeschützt startet.
  sandboxed =
    {
      name, # Ordnername unter ~/.local/share/sandbox
      appId, # für den Wayland-Sicherheitskontext
      pkg,
      bin,
      own ? [ ], # zusätzliche D-Bus-Namen der App
      extraArgs ? [ ], # zusätzliche bwrap-Argumente
    }:
    let
      launcher = pkgs.replaceVarsWith {
        name = "${name}-sandbox";
        src = ./sandbox/run.sh;
        isExecutable = true;
        replacements = {
          inherit (pkgs) runtimeShell;
          coreutils = "${pkgs.coreutils}";
          app = name;
          inherit appId;
          exe = lib.getExe' pkg bin;
          shims = "${xdgOpen}";
          bwrap = "${pkgs.bubblewrap}/bin/bwrap";
          dbusProxy = "${pkgs.xdg-dbus-proxy}/bin/xdg-dbus-proxy";
          wlSecurityContext = "${wlSecurityContext}/bin/wl-security-context";
          dbusRules = lib.escapeShellArgs (dbusRules ++ map (n: "--own=${n}") own);
          folders = lib.escapeShellArgs cfg.folders;
          camera = if cfg.camera then "1" else "0";
          extraArgs = lib.escapeShellArgs extraArgs;
          network = cfg.network;
          notify = "${pkgs.libnotify}/bin/notify-send";
          unshare = "${lib.getBin pkgs.util-linux}/bin/unshare";
          nsenter = "${lib.getBin pkgs.util-linux}/bin/nsenter";
          nft = "${lib.getBin pkgs.nftables}/bin/nft";
          pasta = "${lib.getBin pkgs.passt}/bin/pasta";
          lanBlock = "${./sandbox/lan-block.nft}";
        };
      };
    in
    pkgs.symlinkJoin {
      name = "${name}-sandboxed";
      paths = [ pkg ];
      postBuild = ''
        rm -rf $out/bin
        install -Dm755 ${launcher} $out/bin/${bin}

        for f in $out/share/applications/*.desktop $out/share/dbus-1/services/*.service; do
          [ -L "$f" ] || continue
          orig=$(readlink -f "$f")
          rm "$f"
          sed 's|${pkg}/bin/|'"$out"'/bin/|g' "$orig" > "$f"
        done
      '';
      meta.mainProgram = bin;
    };

  # Vencord aus nixpkgs (dort ohne Updater gebaut) statt selbst nachgeladen. Dafür wird
  # Vesktop lokal gebaut (1–2 Minuten, Abhängigkeiten kommen aus dem Cache).
  vesktop =
    if config.my.vesktop.systemVencord then
      pkgs.vesktop.override { withSystemVencord = true; }
    else
      pkgs.vesktop;
in
{
  options.my = {
    sandbox = {
      folders = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "Downloads" ];
        example = [
          "Downloads"
          "Pictures/Screenshots"
        ];
        description = "Ordner (relativ zu ~), die Vesktop und AyuGram lesen und beschreiben dürfen.";
      };
      camera = lib.mkEnableOption "Webcam in Vesktop und AyuGram (Videoanrufe)";
      network = lib.mkOption {
        type = lib.types.enum [
          "internet"
          "host"
        ];
        default = "internet";
        description = ''
          "internet": eigenes Netz über pasta, nur Internet (kein localhost, kein Heimnetz).
          "host": Netz des Rechners wie jedes andere Programm (zur Fehlersuche).
        '';
      };
    };
    vesktop.systemVencord =
      lib.mkEnableOption "Vencord aus nixpkgs statt selbst aktualisierend (Vesktop wird dafür lokal gebaut)"
      // {
        default = true;
      };
  };

  # nftables (für sandbox/lan-block.nft) schon beim Start laden, nicht erst auf Anfrage aus
  # dem Namespace der App. Meist lädt Mullvad es ohnehin.
  config.boot.kernelModules = lib.optional (cfg.network == "internet") "nf_tables";

  config.environment.systemPackages =
    lib.optional config.my.vesktop.enable (sandboxed {
      name = "vesktop";
      appId = "dev.vencord.Vesktop";
      pkg = vesktop;
      bin = "vesktop";
      # Vorlesen (TTS) bräuchte den Sprachdienst außerhalb der Sandbox
      extraArgs = [
        "--setenv"
        "NIXOS_SPEECH"
        "False"
      ];
    })
    ++ lib.optional config.my.ayugram.enable (sandboxed {
      name = "ayugram";
      appId = "com.ayugram.desktop";
      pkg = pkgs.ayugram-desktop;
      bin = "AyuGram";
      own = [ "com.ayugram.desktop.*" ]; # ein zweiter Start (oder tg://-Link) geht an die laufende App
    });
}
