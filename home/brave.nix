# Brave – Paket & Startoptionen.
# Richtlinien und Erweiterungen (systemweit erzwungen): modules/programs/brave.nix
{
  programs.brave = {
    enable = true;
    # Schlüssel für Cookies & Co. im Schlüsselbund (gnome-keyring) statt im Klartext
    commandLineArgs = [ "--password-store=gnome-libsecret" ];
  };
}
