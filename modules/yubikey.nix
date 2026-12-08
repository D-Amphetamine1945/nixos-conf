# YubiKey: Smartcard (PIV/OpenPGP), OTP, FIDO2
# GnuPG-Einstellungen (Agent, scdaemon) stehen in home/gpg.nix.
{ pkgs, ... }:
{
  services.pcscd.enable = true; # Smartcard-Dienst (ykman, GnuPG, age-plugin-yubikey)
  services.udev.packages = [ pkgs.yubikey-personalization ];
  hardware.gpgSmartcards.enable = true; # udev-Regeln für GnuPG-Smartcards

  environment.systemPackages = with pkgs; [
    yubikey-manager # ykman
    yubioath-flutter # Yubico Authenticator (TOTP)
    yubikey-personalization
    age-plugin-yubikey # age-/sops-Schlüssel auf dem YubiKey
  ];

  # FIDO2/WebAuthn im Browser funktioniert ohne weitere Einrichtung.
  #
  # Optional: YubiKey als zweiter Faktor für sudo/Login (vorher Schlüssel registrieren:
  #   mkdir -p ~/.config/Yubico && pamu2fcfg > ~/.config/Yubico/u2f_keys)
  # security.pam.u2f = {
  #   enable = true;
  #   settings.cue = true;
  # };
  # security.pam.services.sudo.u2fAuth = true;
}
