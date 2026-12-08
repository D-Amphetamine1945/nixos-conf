# Anwendungen (systemweit). Terminal, Editor, Browser-Konfig usw. liegen in ../home.
{ pkgs, ... }:
let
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
  environment.systemPackages = with pkgs; [
    # Passwörter & Verschlüsselung
    keepassxc
    veracrypt

    # Kommunikation
    signal
    element
    vesktop # Discord-Client mit Vencord
    ayugram-desktop # Telegram-Client

    # Browser (Brave: siehe brave.nix + home/brave.nix)
    mullvad-browser # bewusst ohne Anpassungen (Fingerprint!)

    # Cloud & Entwicklung
    megacmd
    claude-code

    # Medien
    mpv
  ];

  # ── OBS Studio (Aufnahme & Streaming) ───────────────────────────────
  # Bildschirmaufnahme unter Wayland: Quelle "Bildschirmaufnahme (PipeWire)",
  # Hyprland fragt dann, welcher Bildschirm/welches Fenster.
  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      obs-pipewire-audio-capture # Ton einzelner Apps aufnehmen statt nur "alles"
    ];
    # Virtuelle Kamera (OBS-Bild als Webcam in Signal, Element …), braucht ein Kernelmodul:
    # enableVirtualCamera = true;
  };
}
