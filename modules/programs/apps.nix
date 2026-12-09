# Anwendungen (systemweit). Terminal, Editor, Browser-Konfig usw. liegen in ../../home.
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

  # Hängt den Schalter über einen Wrapper an. Bewusst nicht per
  # .override { commandLineArgs = …; }: Das ändert das Paket selbst, es liegt dann nicht
  # mehr im Binary-Cache und wird lokal aus dem Quellcode gebaut.
  withKeyring =
    pkg: bin:
    pkgs.symlinkJoin {
      name = "${bin}-keyring";
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/${bin} --add-flags "${keyringFlag}"
      '';
    };

  signal = withKeyring pkgs.signal-desktop "signal-desktop";
  element = withKeyring pkgs.element-desktop "element-desktop";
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
