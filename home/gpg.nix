# GnuPG mit Agent – funktioniert auch mit OpenPGP-Schlüsseln auf dem YubiKey
{ pkgs, ... }:
{
  programs.gpg = {
    enable = true;
    # scdaemon greift über pcscd auf den YubiKey zu, statt ihn exklusiv zu
    # belegen – sonst blockieren sich GnuPG und ykman gegenseitig.
    scdaemonSettings.disable-ccid = true;
  };

  services.gpg-agent = {
    enable = true;
    enableZshIntegration = true;
    # Passwort-/PIN-Dialog (auch für die YubiKey-PIN). Explizit gesetzt, sonst greift
    # der eingebaute Standard von GnuPG. gnome3 nutzt den Prompter von gnome-keyring
    # (gcr) und fällt im Terminal ohne Desktop auf eine Textabfrage zurück.
    pinentry.package = pkgs.pinentry-gnome3;
    defaultCacheTtl = 1800; # 30 min
    maxCacheTtl = 7200; # 2 h
  };
}
