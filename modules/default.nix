# Alle System-Module (NixOS). Benutzer-Konfiguration liegt in ../home.
{
  imports = [
    ./features.nix # Schalter für optionale Programme

    # Grundsystem
    ./system/core.nix
    ./system/desktop.nix
    ./system/gpu.nix
    ./system/yubikey.nix
    ./system/vm-guest.nix # Gast-Werkzeuge, wenn dieser Rechner eine VM ist

    # Booten
    ./boot/loader.nix
    ./boot/secureboot.nix
    ./boot/splash.nix

    # Netzwerk
    ./network/base.nix
    ./network/dns.nix

    # VPN
    ./vpn/mullvad.nix
    ./vpn/company-vpn.nix

    # Sicherheit
    ./security/secrets.nix
    ./security/usbguard.nix
    ./security/emergency.nix
    ./security/usb-lock-guard.nix
    ./security/lockscreen-guard.nix
    ./security/sandbox.nix # Vesktop und AyuGram isoliert
    ./security/camera-mic.nix # Kamera- und Mikrofon-Schalter (Kontrollzentrum)

    # Härtung
    ./hardening/kernel.nix
    ./hardening/memory.nix
    ./hardening/luks-wipe.nix
    ./hardening/traces.nix

    # Dienste
    ./services/mega.nix
    ./services/backup.nix
    ./services/log-archive.nix
    ./services/update-reminder.nix

    # Programme
    ./programs/apps.nix
    ./programs/brave.nix
    ./programs/gaming.nix
    ./programs/dev.nix
    ./programs/vms.nix

    # Tools
    ./tools/cli.nix
    ./tools/network.nix
  ];
}
