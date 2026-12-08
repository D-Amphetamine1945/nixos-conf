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
    ./backup.nix
    ./security.nix
    ./notion.nix
  ];
}
