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
  secretsFile = ../../secrets/secrets.yaml;
  # Hier liegen die Passwort-Hashes, die NixOS tatsächlich setzt (siehe loginPasswords unten)
  passwordDir = "/run/login-passwords";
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

      # Login-Passwörter als Hash, siehe unten
      "user/password".neededForUsers = true;
      "root/password".neededForUsers = true;

      # Ort fürs Wetter in der Waybar ("Ort, Land"), home/waybar.nix
      "weather/location".owner = username;
    };
  };

  # ── Login-Passwörter aus sops ───────────────────────────────────────
  # Hash in secrets.yaml → user/password und root/password (erzeugen: secrets/README.md).
  # `passwd` wirkt nicht mehr dauerhaft: Passwort ändern = neuer Hash + rebuild.
  users.mutableUsers = false;
  users.users.${username}.hashedPasswordFile = "${passwordDir}/${username}";
  users.users.root.hashedPasswordFile = "${passwordDir}/root";

  # Schutz vor Aussperren: Fehlt eine Passwort-Datei, sperrt NixOS das Konto ("!"). Das
  # passiert, wenn dieser Rechner secrets.yaml nicht entschlüsseln kann – z. B. nach einer
  # (Neu-)Installation, solange der nixbox-Schlüssel fehlt (secrets/README.md, Schritt 3).
  # Dann bleibt stattdessen das bisherige Passwort aus /etc/shadow, mit Warnung beim rebuild.
  # Läuft nach dem Entschlüsseln (setupSecretsForUsers), vor dem Setzen der Konten (users).
  system.activationScripts.loginPasswords = {
    deps = [ "setupSecretsForUsers" ];
    text = ''
      install -d -m 0700 ${passwordDir}
      set_password() { # $1 = Benutzer, $2 = von sops entschlüsselte Datei
        if [ -s "$2" ] && grep -qE '^\$[0-9a-z]+\$' "$2"; then
          install -m 0600 "$2" "${passwordDir}/$1"
        else
          old=$(grep "^$1:" /etc/shadow | cut -d: -f2 || true)
          # Nie leer schreiben – ein leerer Hash hieße Login OHNE Passwort. "!" = gesperrt.
          (umask 077; printf '%s\n' "''${old:-!}" > "${passwordDir}/$1")
          echo "warning: Passwort für '$1' nicht aus sops entschlüsselbar – das bisherige bleibt (secrets/README.md)" >&2
        fi
      }
      set_password root ${config.sops.secrets."root/password".path}
      set_password ${username} ${config.sops.secrets."user/password".path}
    '';
  };
  system.activationScripts.users.deps = [ "loginPasswords" ];

  environment.systemPackages = with pkgs; [
    sops
    age
    mkpasswd # Passwort-Hashes: mkpasswd -m yescrypt
  ];
}
