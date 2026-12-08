# Secrets mit sops-nix – Anleitung: secrets/README.md
#
#   1. Wert verschlüsselt eintragen:   sops secrets/secrets.yaml   (oder Alias `secrets`)
#   2. Hier unter `sops.secrets` mit demselben Namen deklarieren
#   3. Verwenden über config.sops.secrets."<name>".path
#      → zur Laufzeit /run/secrets/<name>, landet nie im Nix-Store
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  secretsFile = ../secrets/secrets.yaml;
in
{
  sops = {
    # Eigener Host-Schlüssel dieses Rechners (nur für root lesbar) – NICHT dein
    # Recovery-Schlüssel. Erzeugen: siehe secrets/README.md, Schritt 3.
    age.keyFile = "/var/lib/sops-nix/key.txt";
    defaultSopsFile = lib.mkIf (builtins.pathExists secretsFile) secretsFile;

    secrets = {
      # ── Beispiele (Name = Pfad in secrets.yaml, "/" = Verschachtelung) ──

      # Nur für root lesbar, z. B. für Systemdienste wie WireGuard:
      # "wireguard/wg0" = { };

      # Für deinen Benutzer lesbar, z. B. API-Tokens:
      # "api/github" = { owner = username; };

      # Login-Passwort als Hash (erzeugen: mkpasswd -m yescrypt), siehe unten:
      # "user/password" = { neededForUsers = true; };
    };
  };

  # Login-Passwort aus sops statt per `passwd` (erst aktivieren, wenn das Secret existiert!):
  # users.mutableUsers = false;
  # users.users.${username}.hashedPasswordFile = config.sops.secrets."user/password".path;

  environment.systemPackages = with pkgs; [
    sops
    age
    mkpasswd # Passwort-Hashes: mkpasswd -m yescrypt
  ];
}
