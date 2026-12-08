# GnuPG mit Agent – funktioniert auch mit OpenPGP-Schlüsseln auf dem YubiKey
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
    # Passwort-Dialog: pinentry-gnome3 (Home-Manager-Standard, passt zu gnome-keyring)
    defaultCacheTtl = 1800; # 30 min
    maxCacheTtl = 7200; # 2 h
  };
}
