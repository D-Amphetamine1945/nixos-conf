# Secrets (sops-nix)

Passwörter, Schlüssel und Tokens liegen **verschlüsselt** in `secrets/secrets.yaml` und
dürfen so ins Repo. Beim Booten entschlüsselt NixOS sie nach `/run/secrets/…`. Sie landen
nie im Nix-Store.

**Prinzip:** age-Schlüssel mit je einer Aufgabe. Unter NixOS liegt kein privater Schlüssel
im Klartext in deinem Home-Verzeichnis. Ausnahme ist der `dev`-Schlüssel auf dem Windows-PC.

| Schlüssel | Aufgabe | Privater Teil liegt … |
|---|---|---|
| `recovery` | Notfall, z. B. wenn der YubiKey verloren geht | **nur** in KeePassXC, nie als Datei |
| `dev` | Secrets am Windows-PC bearbeiten, ohne YubiKey | **im Klartext** in `%APPDATA%\sops\age\keys.txt` |
| `yubikey` | Secrets bearbeiten (`secrets`) | auf dem YubiKey (verlangt Berührung) |
| `nixbox` | beim Booten entschlüsseln | in `/var/lib/sops-nix/key.txt`, nur root kann ihn lesen |
| `logs` | **kein sops-Schlüssel**: verschlüsselt nur das Log-Archiv (README → Log-Archiv) | **nur** in KeePassXC, nie als Datei |

> Das Repo ist öffentlich. Wer einen der privaten Schlüssel bekommt, kann alle Secrets lesen,
> auch alte Versionen aus der Git-Historie. Unter NixOS kommt ein Prozess mit deinen
> Benutzerrechten (z. B. ein bösartiges npm-Paket) an keinen davon heran. **Auf dem Windows-PC
> schon:** Jedes Programm, das dort unter deinem Konto läuft, kann den `dev`-Schlüssel lesen.

Die öffentlichen Teile (`age1…`) kommen in `.sops.yaml`. Fehlende Schlüssel lassen sich später
ergänzen: in `creation_rules` einkommentieren, dann `sops updatekeys secrets/secrets.yaml`.
**Vor dem nächsten `nixos-rebuild`** muss aber `nixbox` dabei sein, sonst kann NixOS die
Secrets beim Booten nicht entschlüsseln.

## 1. Recovery-Schlüssel (einmalig)

```sh
age-keygen        # ohne -o: Ausgabe nur im Terminal, es entsteht keine Datei
```

Unter Windows vorher `winget install FiloSottile.age SecretsOPerationS.SOPS`, sonst unter
NixOS ausführen (`age` ist installiert).

- Die komplette Ausgabe (`# public key: age1…` und `AGE-SECRET-KEY-1…`) als Eintrag in
  KeePassXC speichern.
- Den Wert `age1…` in `.sops.yaml` bei `&recovery` eintragen.
- Terminal schließen.

`age-keygen` (ab age 1.4) erzeugt standardmäßig einen Post-Quanten-Schlüssel (`age1pq1…`,
rund 2000 Zeichen lang). sops kann damit umgehen.

## 1b. DEV-Schlüssel (Windows-PC, schon eingerichtet)

Damit lassen sich Secrets am Windows-PC anlegen, bevor YubiKey und `nixbox` eingerichtet sind.
Angelegt mit:

```sh
age-keygen -o "$APPDATA/sops/age/keys.txt"      # Git Bash; gibt "Public key: age1pq1…" aus
```

sops findet die Datei dort automatisch. Der öffentliche Teil steht in `.sops.yaml` bei `&dev`.

**Wieder abschaffen**, z. B. wenn der YubiKey läuft oder der PC weggegeben wird: `- *dev` in
`.sops.yaml` löschen, `sops updatekeys secrets/secrets.yaml` ausführen, dann `keys.txt`
löschen. Wurde der PC kompromittiert, siehe [Notfall](#notfall).

## 2. YubiKey-Schlüssel (einmalig pro YubiKey)

Unter NixOS (pcscd und `age-plugin-yubikey` sind schon eingerichtet):

```sh
age-plugin-yubikey                    # interaktiv: Identität auf dem YubiKey anlegen
age-plugin-yubikey --list             # zeigt den Empfänger age1yubikey1…
mkdir -p ~/.config/sops/age
age-plugin-yubikey --identity > ~/.config/sops/age/keys.txt
```

- `age1yubikey1…` in `.sops.yaml` bei `&yubikey` eintragen.
- `keys.txt` enthält hier **nur einen Verweis** auf den YubiKey, nicht den Schlüssel selbst.
  Ohne den eingesteckten YubiKey und deine Berührung ist die Datei nutzlos.

## 3. Host-Schlüssel (auf dem NixOS-Rechner, einmalig pro Rechner)

```sh
sudo install -d -m 700 /var/lib/sops-nix
sudo age-keygen -o /var/lib/sops-nix/key.txt      # gibt "Public key: age1…" aus
sudo chmod 600 /var/lib/sops-nix/key.txt
```

- `age1…` in `.sops.yaml` bei `&nixbox` eintragen (später nochmal anzeigen:
  `sudo age-keygen -y /var/lib/sops-nix/key.txt`).
- Gibt es `secrets.yaml` schon, für den neuen Schlüssel neu verschlüsseln:
  `sops updatekeys secrets/secrets.yaml` (YubiKey berühren).
- Diese Datei nicht kopieren oder sichern. Bei einer Neuinstallation einfach einen neuen
  Schlüssel erzeugen und `sops updatekeys` ausführen.

## 4. Secrets anlegen und bearbeiten

Im Repo-Ordner (dort liegt `.sops.yaml`):

```sh
sops secrets/secrets.yaml     # NixOS: einfach `secrets` (YubiKey berühren)
```

Es öffnet sich ein Editor mit Klartext. Beim Speichern verschlüsselt sops automatisch:

```yaml
restic:
  password: <langes zufälliges Passwort>   # für das Backup, siehe README → Backup
company_vpn:                               # WireGuard-Tunnel aus modules/vpn/company-vpn.nix
  privateKey: <PrivateKey aus [Interface]>
  presharedKey: <PresharedKey aus [Peer]>
  publicKey: <PublicKey aus [Peer]>
  endpoint: <Endpoint aus [Peer], host:port>
user:
  password: '$y$j9T$…'                     # Login-Passwort, siehe Abschnitt 6
root:
  password: '$y$j9T$…'
duress:
  password: '$y$j9T$…'                     # optional: Duress-Passwort, siehe Abschnitt 7
weather:
  location: <Ort, Land>                    # Wetter in der Waybar, z. B. "Berlin, Germany"
```

Danach `git add secrets/secrets.yaml`. Die Datei ist verschlüsselt und darf ins Repo.

## 5. In der Config verwenden

In `modules/security/secrets.nix` deklarieren (Name = Pfad in der YAML-Datei):

```nix
sops.secrets."wireguard/wg0" = { };                      # nur root
sops.secrets."api/foo" = { owner = username; };          # für deinen Benutzer lesbar
```

**Als Datei:** Viele NixOS-Optionen erwarten einen Dateipfad, z. B. für WireGuard:

```nix
networking.wg-quick.interfaces.wg0.privateKeyFile = config.sops.secrets."wireguard/wg0".path;
```

**Als Teil einer Config-Datei:** Sollen auch Werte geheim bleiben, für die es keine
`…File`-Option gibt (z. B. Endpoint eines VPNs), eine sops-Vorlage nehmen
(`sops.templates`, Platzhalter `config.sops.placeholder."<name>"`). Beispiel: `company_vpn`
in `modules/vpn/company-vpn.nix`.

**Tokens für die Shell:** nicht global in der zsh exportieren. Sonst sieht jeder Prozess aus
dem Terminal den Token, auch Install-Skripte von npm- oder pip-Paketen.

- **GitHub:** `gh auth login`. Der Token liegt dann im Schlüsselbund, `git push` über https
  nutzt ihn automatisch. Er gehört gar nicht in sops.
- **Andere Tokens:** nur pro Projekt über direnv, in der `.envrc` des Projekts:
  ```sh
  export FOO_TOKEN="$(cat /run/secrets/api/foo)"
  ```

## 6. Login-Passwörter (Benutzer und root)

Die Passwörter von deinem Benutzer und root kommen aus `user/password` und `root/password`
(`modules/security/secrets.nix`). Dort steht nur der **Hash**, nie das Passwort selbst. `passwd` wirkt
nicht mehr dauerhaft.

**Passwort ändern:** Hash erzeugen, in `secrets.yaml` eintragen (in `'…'`), `rebuild`.

```sh
mkpasswd -m yescrypt      # NixOS
openssl passwd -6         # Windows (Git Bash)
```

**Schutz vor Aussperren:** Kann der Rechner `secrets.yaml` nicht entschlüsseln (z. B. nach
einer Neuinstallation, solange Schritt 3 fehlt), bleibt das bisherige Passwort, und der
`rebuild` warnt: „Passwort für … nicht aus sops entschlüsselbar“. Sobald der `nixbox`-Schlüssel
eingetragen ist, gilt beim nächsten `rebuild` das Passwort aus `secrets.yaml`.

**Beim ersten Umstellen** (oder nach einer Passwortänderung) vorsichtig testen:

1. `sudo -i`: eine Root-Shell offen lassen.
2. `nh os test`: aktiviert die Config, ohne sie zum Boot-Standard zu machen.
3. `Strg+Alt+F3`: auf der Textkonsole mit dem neuen Passwort anmelden.
4. Klappt es: `rebuild`. Wenn nicht: in der Root-Shell `passwd <benutzer>` (hält bis zum
   nächsten rebuild) und `secrets.yaml` korrigieren.

Die vorherige Generation im Bootmenü hilft hier **nicht**: Sie stellt das alte Passwort nicht
wieder her.

## 7. Duress-Passwort (optional)

Wird es bei gesperrtem Bildschirm eingegeben, geht der Rechner sofort aus
(README → Sperrbildschirm-Wächter). Wie bei den Login-Passwörtern steht nur der Hash in
`secrets.yaml`, unter `duress/password` (in `'…'`):

```sh
mkpasswd -m yescrypt      # NixOS
openssl passwd -6         # Windows (Git Bash)
```

Erst eintragen, dann in `hosts/desktop/default.nix` `my.lockscreenGuard.duress = true;` setzen
und `rebuild`. Ohne den Eintrag fehlt sops-nix der Wert. Anders als die übrigen Secrets ist
dieser Hash für deinen Benutzer lesbar, weil hyprlock als dein Benutzer prüft. Ein Programm
unter deinem Konto erfährt daraus nur, dass es ein Duress-Passwort gibt, und könnte höchstens
versuchen, es offline zu erraten. Deshalb kein kurzes Passwort nehmen.

## Notfall

**YubiKey verloren:** mit dem Recovery-Schlüssel aus KeePassXC bearbeiten, ohne ihn als
Datei abzulegen:

```sh
read -rs SOPS_AGE_KEY && export SOPS_AGE_KEY   # AGE-SECRET-KEY-1… einfügen, Enter
sops secrets/secrets.yaml
unset SOPS_AGE_KEY
```

Danach einen neuen YubiKey einrichten (Schritt 2), in `.sops.yaml` den alten ersetzen und
`sops updatekeys secrets/secrets.yaml` ausführen.

**Schlüssel kompromittiert** (Rechner, YubiKey oder Recovery): den Schlüssel in `.sops.yaml`
ersetzen und `sops updatekeys` ausführen. **Das allein reicht nicht.** Alte Versionen von
`secrets.yaml` in der Git-Historie bleiben mit dem alten Schlüssel lesbar. Deshalb die
betroffenen Secrets selbst ändern: Passwörter, Tokens und WireGuard-Schlüssel neu erzeugen.
