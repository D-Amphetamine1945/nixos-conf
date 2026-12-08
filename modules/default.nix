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
    ./docker.nix
    ./gaming.nix
    ./secrets.nix
  ];
}
