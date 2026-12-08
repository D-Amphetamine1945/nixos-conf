# Secrets mit sops-nix (z. B. WireGuard-Schlüssel) – Einrichtung: secrets/README.md
{ lib, pkgs, ... }:
let
  secretsFile = ../secrets/secrets.yaml;
in
{
  sops = {
    age.keyFile = "/var/lib/sops-nix/key.txt";
    # Erst aktiv, sobald secrets/secrets.yaml existiert
    defaultSopsFile = lib.mkIf (builtins.pathExists secretsFile) secretsFile;

    # Beispiel – verfügbar unter config.sops.secrets."wireguard/wg0".path:
    # secrets."wireguard/wg0" = { };
  };

  environment.systemPackages = with pkgs; [
    sops
    age
  ];
}
