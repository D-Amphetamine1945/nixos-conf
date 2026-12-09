# Alle System-Module (NixOS). Benutzer-Konfiguration liegt in ../home.
{
  imports = [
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
    ./traces.nix
    ./log-archive.nix
    ./notion.nix
  ];
}
