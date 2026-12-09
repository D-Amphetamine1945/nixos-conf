# Alle System-Module (NixOS). Benutzer-Konfiguration liegt in ../home.
{
  imports = [
    ./features.nix
    ./core.nix
    ./gpu.nix
    ./desktop.nix
    ./network.nix
    ./apps.nix
    ./brave.nix
    ./virtualisation.nix
    ./dev.nix
    ./gaming.nix
    ./yubikey.nix
    ./secrets.nix
    ./mega.nix
    ./backup.nix
    ./security.nix
    ./secureboot.nix
    ./boot-splash.nix
    ./traces.nix
    ./log-archive.nix
    ./notion.nix
  ];
}
