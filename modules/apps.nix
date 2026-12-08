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
}
