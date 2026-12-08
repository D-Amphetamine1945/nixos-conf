# Secrets (sops-nix)

Passwörter, Schlüssel und Tokens liegen **verschlüsselt** in `secrets/secrets.yaml` und
dürfen so ins Repo. Beim Booten entschlüsselt NixOS sie nach `/run/secrets/…`. Sie landen
nie im Nix-Store.

**Prinzip:** ein persönlicher age-Schlüssel.

- Öffentlicher Teil (`age1…`) → `.sops.yaml` im Repo
- Privater Teil (`AGE-SECRET-KEY-1…`) → **nur** bei dir: in KeePassXC sichern, plus je eine
  Kopie auf jedem Rechner, der Secrets bearbeiten oder entschlüsseln soll

> Geht der private Schlüssel verloren, sind alle Secrets weg. Also unbedingt in KeePassXC sichern.

## 1. Schlüssel erzeugen (einmalig)

**Unter Windows (PowerShell):**

```powershell
winget install FiloSottile.age SecretsOPerationS.SOPS
# neues Terminal öffnen, dann:
New-Item -ItemType Directory -Force "$env:APPDATA\sops\age" | Out-Null
age-keygen -o "$env:APPDATA\sops\age\keys.txt"
```

**Oder unter NixOS:**

```sh
mkdir -p ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt
```

`age-keygen` gibt `Public key: age1…` aus. Diesen Wert in `.sops.yaml` bei `&personal` eintragen.
Den Inhalt von `keys.txt` als Eintrag in KeePassXC sichern.

## 2. Secrets anlegen und bearbeiten

Im Repo-Ordner (dort liegt `.sops.yaml`):

```sh
sops secrets/secrets.yaml     # NixOS: einfach `secrets`
```

Unter Windows vorher den Editor setzen: `$env:EDITOR = "code --wait"`.
Immer `/` im Pfad verwenden.

Es öffnet sich ein Editor mit Klartext. Beim Speichern verschlüsselt sops automatisch:

```yaml
wireguard:
  wg0: <privater WireGuard-Schlüssel>
api:
  github: ghp_xxxxxxxxxxxx
user:
  password: $y$j9T$…            # Hash von: mkpasswd -m yescrypt
```

Danach `git add secrets/secrets.yaml`, die Datei ist verschlüsselt und darf ins Repo.

## 3. In der Config verwenden

In `modules/secrets.nix` deklarieren (Name = Pfad in der YAML-Datei):

```nix
sops.secrets."wireguard/wg0" = { };                      # nur root
sops.secrets."api/github" = { owner = username; };       # für deinen Benutzer lesbar
```

**Als Datei:** Viele NixOS-Optionen erwarten einen Dateipfad, z. B. für WireGuard:

```nix
networking.wg-quick.interfaces.wg0.privateKeyFile = config.sops.secrets."wireguard/wg0".path;
```

**Als Umgebungsvariable** in der Shell (z. B. in `home/terminal.nix`):

```nix
programs.zsh.initContent = ''
  [ -r /run/secrets/api/github ] && export GITHUB_TOKEN="$(< /run/secrets/api/github)"
'';
```

**Login-Passwort:** In `modules/secrets.nix` die Beispielzeilen zu `user/password` einkommentieren.
Aber erst, wenn das Secret existiert, sonst kannst du dich nicht mehr anmelden.

## 4. Schlüssel auf den NixOS-Rechner bringen

Vor dem ersten `rebuild` mit Secrets, damit das System entschlüsseln kann:

```sh
# privaten Schlüssel (aus KeePassXC) nach ~/.config/sops/age/keys.txt legen, dann:
sudo install -D -m 600 ~/.config/sops/age/keys.txt /var/lib/sops-nix/key.txt
```

## Weitere Schlüssel (z. B. YubiKey)

Optionaler zweiter Schlüssel nur zum Bearbeiten (verlangt Berührung, taugt also nicht fürs Booten):

```sh
age-plugin-yubikey                 # interaktiv: Identität auf dem YubiKey anlegen
age-plugin-yubikey --list          # zeigt den Empfänger age1yubikey1…
```

Den Empfänger in `.sops.yaml` bei `&yubikey` eintragen, die Zeilen einkommentieren und
die vorhandenen Secrets neu verschlüsseln:

```sh
sops updatekeys secrets/secrets.yaml
```
