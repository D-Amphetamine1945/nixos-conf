# Brave – Paket & Startoptionen.
# Richtlinien und Erweiterungen (systemweit erzwungen): modules/brave.nix
{
  programs.brave = {
    enable = true;
    # Passwörter & Cookies im Schlüsselbund (gnome-keyring) statt im Klartext
    commandLineArgs = [ "--password-store=gnome-libsecret" ];
  };
}
