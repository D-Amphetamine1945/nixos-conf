# Anwendungen (systemweit). Terminal, Editor, Browser-Konfig usw. liegen in ../home.
# Optionale Programme haben einen Schalter my.<name>.enable (modules/features.nix).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  my = config.my;

  # Signal und Element sollen ihre Schlüssel im Schlüsselbund (gnome-keyring)
  # ablegen. Unter Hyprland erkennen Electron-Apps den Desktop nicht und
  # würden sonst den unverschlüsselten "basic"-Speicher nutzen.
  keyringFlag = "--password-store=gnome-libsecret";

  signal = pkgs.symlinkJoin {
    name = "signal-desktop-keyring";
    paths = [ pkgs.signal-desktop ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/signal-desktop --add-flags "${keyringFlag}"
    '';
  };

  element = pkgs.element-desktop.override { commandLineArgs = keyringFlag; };
in
{
  environment.systemPackages =
    with pkgs;
    [
      # Passwörter & Verschlüsselung
      keepassxc
      veracrypt

      # Cloud (Backup und Log-Archiv laden über MEGAcmd hoch)
      megacmd

      # Medien
      mpv
    ]
    # Kommunikation
    ++ lib.optional my.signal.enable signal
    ++ lib.optional my.element.enable element
    ++ lib.optional my.vesktop.enable vesktop # Discord-Client mit Vencord
    ++ lib.optional my.ayugram.enable ayugram-desktop # Telegram-Client
    # Browser (Brave: siehe brave.nix + home/brave.nix)
    ++ lib.optional my.mullvadBrowser.enable mullvad-browser # bewusst ohne Anpassungen (Fingerprint!)
    # Entwicklung
    ++ lib.optional my.claudeCode.enable claude-code;

  # ── OBS Studio (Aufnahme & Streaming) ───────────────────────────────
  # Bildschirmaufnahme unter Wayland: Quelle "Bildschirmaufnahme (PipeWire)",
  # Hyprland fragt dann, welcher Bildschirm/welches Fenster.
  programs.obs-studio = {
    enable = my.obs.enable;
    plugins = with pkgs.obs-studio-plugins; [
      obs-pipewire-audio-capture # Ton einzelner Apps aufnehmen statt nur "alles"
    ];
    # Virtuelle Kamera (OBS-Bild als Webcam in Signal, Element …), braucht ein Kernelmodul:
    # enableVirtualCamera = true;
  };
}
