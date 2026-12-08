# nixos-conf

NixOS-Desktop mit **Hyprland**, durchgehend im Farbschema **[Gogh](https://github.com/Gogh-Co/Gogh/blob/master/themes/Gogh.yml)**.
Flake + Home Manager, nixpkgs-unstable.

## Inhalt

| Bereich | Was |
|---|---|
| Desktop | Hyprland (Lua-Config), greetd + tuigreet, Waybar, Fuzzel, Mako, hyprlock, hypridle, hyprpaper, hyprpolkitagent, Power-Menü, Nachtlicht (hyprsunset) |
| Apps | Brave, Mullvad Browser, KeePassXC, VeraCrypt, Signal, Element, Vesktop (Vencord), AyuGram, MEGAcmd, Claude Code, VS Code, Notion (Web-App), OBS Studio, GNOME Text Editor (`$EDITOR`) |
| Sicherheit | USBGuard, Ruhezustand (Hibernation) aus, MAC-Randomisierung, Mullvad verbindet beim Booten |
| Dateien & Medien | PCManFM, xarchiver (+ unrar), imv (Bilder), zathura (PDF), mpv |
| Terminal | Ghostty, zsh + Starship, bat, btop, htop, ripgrep, fd, git, gh, fastfetch (Alias `neofetch`) |
| Entwicklung | Rust (cargo, rustc, clippy, rustfmt, rust-analyzer), Node.js + npm, TypeScript, tsx, nodemon, pnpm, ESLint, Prettier, Python + uv + ruff, direnv + nix-direnv, nix-ld |
| Container | Docker rootless (Engine + CLI, compose, buildx) |
| YubiKey & GnuPG | pcscd, ykman, Yubico Authenticator, age-plugin-yubikey, GnuPG + Agent |
| Netzwerk | NetworkManager, Cloudflare-DNS (IPv4/IPv6, DNS-over-TLS), Mullvad VPN, WireGuard, nmap, whois, dig, mtr, traceroute, iperf3, tcpdump, Wireshark, bandwhich |
| VMs | QEMU/KVM, libvirt, virt-manager, swtpm (TPM für Windows 11), Mullvad-Kill-Switch, QEMU ohne root |
| Gaming | Steam, Proton-GE, GameMode, Gamescope, MangoHud |
| Verschlüsselung | age, sops-nix, VeraCrypt |
| Backup | restic: `~/Documents` täglich auf externe Platte |

## Struktur

```
flake.nix                  Einstiegspunkt – Benutzername & Hostname hier
theme/gogh.nix             Farbpalette – alle Farben kommen von hier
hosts/desktop/             Rechner-spezifisch (GPU, Hardware, stateVersion)
modules/                   System (NixOS)
  core.nix                 Boot, Nix, Sprache, Benutzer, System-Tools
  gpu.nix                  Treiber für amd / nvidia / intel
  desktop.nix              Hyprland, Login, Audio, Schlüsselbund, Schriften
  network.nix              DNS, Mullvad, WireGuard, Netzwerk-Tools
  apps.nix                 Anwendungen
  brave.nix                Brave-Richtlinien + Erweiterungen
  virtualisation.nix       QEMU / libvirt, Mullvad-Kill-Switch für VMs
  dev.nix                  Docker (rootless), nix-ld
  gaming.nix               Steam & Co.
  yubikey.nix              YubiKey (pcscd, udev, Tools)
  secrets.nix              sops-nix – hier Secrets deklarieren
  backup.nix               restic-Backup (Ziel: my.backup in hosts/desktop)
  security.nix             USBGuard, Ruhezustand aus
  notion.nix               Notion als App-Fenster (ungoogled-chromium)
home/                      Benutzer (Home Manager)
  hyprland/hyprland.lua    Hyprland-Config (Tastenkürzel, Monitore, Regeln)
  hyprland/default.nix     hyprlock, hypridle, hyprpaper, Nachtlicht
  editor.nix               GNOME Text Editor + Farbschema, $EDITOR
  powermenu.nix            Power-Menü (Super+Escape)
  dev.nix                  Rust, Node.js/TypeScript, Python, direnv
  desktop-tools.nix        Launcher, Benachrichtigungen, Archive, Bilder, PDF, Standard-Apps
  gpg.nix                  GnuPG + Agent
  waybar.nix, theme.nix, terminal.nix, vscode.nix, …
secrets/                   verschlüsselte Secrets (siehe secrets/README.md)
```

## Vor der Installation anpassen

1. `flake.nix` → `username` und `hostname`
2. `hosts/desktop/default.nix` → `my.gpu` (`"amd"`, `"nvidia"` oder `"intel"`)
3. `home/git.nix` → Name und E-Mail für Git
4. `hosts/desktop/default.nix` → `my.backup` (Ziel des Backups, siehe [Backup](#backup))

## Installation

1. **NixOS installieren** mit dem grafischen ISO-Installer:
   - Benutzername = `username` aus `flake.nix`
   - Desktop: **„No desktop“**
   - Partitionen: „Festplatte löschen“ + **„System verschlüsseln“** (Full-Disk-Encryption, LUKS)
2. Nach dem Neustart das Repo holen:
   ```sh
   nix-shell -p git
   git clone https://github.com/D-Amphetamine1945/nixos-conf.git ~/nixos-conf
   cd ~/nixos-conf
   ```
3. **Hardware-Config übernehmen** (ersetzt den Platzhalter):
   ```sh
   cp /etc/nixos/hardware-configuration.nix hosts/desktop/
   ```
   - **Bei Verschlüsselung (FDE) wichtig:** Der Installer schreibt einige Boot-Zeilen nur in
     seine eigene `configuration.nix`. Diese Zeilen anzeigen:
     ```sh
     grep -nE 'luks|initrd|efiSysMountPoint' /etc/nixos/configuration.nix
     ```
     Alle Treffer, die nicht schon in `hosts/desktop/hardware-configuration.nix` stehen,
     dort ans Ende (vor die letzte `}`) kopieren. Typisch sind
     `boot.initrd.luks.devices."luks-…"` (z. B. für verschlüsselten Swap),
     `boot.initrd.secrets` (Keyfile) und ggf. `boot.loader.efi.efiSysMountPoint`.
     Fehlen sie, fragt das System beim Booten nicht nach dem Passwort oder findet den Swap nicht.
   - `system.stateVersion` aus `/etc/nixos/configuration.nix` in `hosts/desktop/default.nix` übernehmen.
4. **Wichtig für Flakes:** neue Dateien müssen in Git bekannt sein:
   ```sh
   git add -A
   ```
5. System bauen und umschalten (`nixbox` = `hostname` aus `flake.nix`):
   ```sh
   sudo nixos-rebuild switch --flake .#nixbox \
     --option experimental-features "nix-command flakes"
   ```
6. Neustarten → Login über tuigreet → Hyprland startet.
7. **USBGuard-Regeln erzeugen**, solange alle eigenen USB-Geräte stecken (siehe [USBGuard](#usbguard)).

## Alltag

| Befehl | Wirkung |
|---|---|
| `rebuild` | Config anwenden (`nh os switch`) |
| `update` | Pakete aktualisieren (flake.lock) und anwenden |
| `nh clean all` | Alte Generationen löschen (läuft auch automatisch) |
| `sudo nixos-rebuild switch --rollback` | Vorherige Generation (alternativ im Bootmenü wählen) |
| `fwupdmgr update` | Firmware-Updates |
| `edit datei.txt` | Datei im Texteditor öffnen (auch `$EDITOR`; ohne Desktop: nano) |

## Tastenkürzel (Super = Windows-Taste)

| Taste | Aktion |
|---|---|
| `Super + Enter` | Terminal (Ghostty) |
| `Super + Leertaste` | App-Starter (Fuzzel) |
| `Super + E` / `Super + B` | Dateimanager / Brave |
| `Super + Q` | Fenster schließen |
| `Super + F` / `Super + V` | Vollbild / Schwebend |
| `Super + Pfeile` | Fokus wechseln (`+ Shift`: Fenster verschieben) |
| `Super + 1…0` | Workspace (`+ Shift`: Fenster dorthin) |
| `Super + S` | Scratchpad |
| `Super + L` | Sperren |
| `Druck` / `Shift + Druck` | Screenshot Bereich / Bildschirm → Zwischenablage |
| `Super + Druck` | Screenshot Bereich → `~/Pictures/Screenshots` |
| `Super + Escape` | Power-Menü: Sperren, Abmelden, Bereitschaft, Neustart, Herunterfahren (auch ⏻ in der Waybar) |
| `Super + Shift + E` | Hyprland beenden |

## Einmalig von Hand

Diese Einstellungen lassen sich nicht deklarativ setzen:

- **Brave** (Rest per Richtlinie, prüfen unter `brave://policy`):
  - Shields → „Tracker & Werbung blockieren“ auf **Aggressiv**
  - Einstellungen → Datenschutz → **„Do Not Track“** an
  - Optional: Darstellung → Design **GTK**, damit Brave die Gogh-Farben übernimmt
- **KeePassXC** → Einstellungen → Allgemein → Benutzeroberfläche → Design **„Klassisch“** (dann gelten die Gogh-Farben aus Qt)
- **Mullvad VPN** → nichts zu tun, wenn die Kontonummer in `secrets.yaml` unter
  `mullvad/account` steht: Mullvad meldet sich beim Booten selbst an und verbindet sich, noch
  vor dem Login (App über das VPN-Symbol in der Waybar). Standard bei jedem Start:
  **Lockdown-Modus** (ohne VPN gar kein Internet) und **Multihop** (Frankfurt → zufälliger
  Ausgang). Änderungen in der App gelten bis zum Neustart (`modules/network.nix`).
  WLAN mit Login-Seite: `mullvad lockdown-mode set off`, im Browser anmelden, Mullvad
  verbinden, dann wieder `mullvad lockdown-mode set on`.
- **Notion** → im Notion-Fenster einmal anmelden, das bleibt gespeichert. Links aus Notion öffnen
  sich im selben Chromium-Profil, nicht in Brave.
- **Monitore**: Auflösung, Bildrate und Anordnung in `home/hyprland/hyprland.lua` (Namen: `hyprctl monitors`)

Eigene Themes ohne Nix-Anbindung: Vesktop, AyuGram, Steam, Signal.

## DNS

Systemweit **Cloudflare** (`1.1.1.1`, `1.0.0.1`, `2606:4700:4700::1111`, `2606:4700:4700::1001`)
über systemd-resolved, **ausschließlich verschlüsselt** (DNS-over-TLS mit Zertifikatsprüfung,
kein Rückfall auf Klartext). In Netzen, die Port 853 blocken (manche Hotel-/Bahn-WLANs mit
Login-Seite), gibt es dadurch kein DNS. Dann Mullvad verbinden. DNS vom Router wird ignoriert;
lokale Namen stehen deshalb fest in `networking.hosts` (`modules/network.nix`),
z. B. `fritz.box` → `192.168.178.1`.
Ist Mullvad verbunden, nutzt das System Mullvads DNS. Brave nutzt zusätzlich
Cloudflare per DNS-over-HTTPS.

Prüfen: `resolvectl status` (Zeile `DNSOverTLS` bzw. `+DNSOverTLS`). Nach dem ersten
Rebuild einmal **mit verbundenem Mullvad** testen, ob `dig example.com` antwortet.

## Entwicklung

- `cargo install …` landet in `~/.cargo/bin`, `npm install -g …` in `~/.npm-global` (beides im PATH).
- Python: Pakete pro Projekt mit `uv` (`uv init`, `uv add requests`, `uv run …`). Ein globales
  `pip install` ist unter NixOS gesperrt.
- Bibliotheken für Projekte (openssl, Python-Pakete …) nicht global installieren, sondern pro
  Projekt: `flake.nix` mit `devShells` + `.envrc` mit `use flake` → `direnv allow`.
- Docker läuft **rootless**: Der Daemon gehört deinem Benutzer (`systemctl --user status docker`),
  es gibt keine Gruppe `docker` mit faktischen Root-Rechten. Ports unter 1024 lassen sich nicht
  direkt freigeben (`-p 8080:80` statt `-p 80:80`). Container-Traffic läuft als normaler
  Benutzer-Prozess und damit auch durch den Mullvad-Tunnel.

## Secrets

Passwörter, Schlüssel und Tokens verschlüsselt im Repo (sops + age). Drei Schlüssel:
Recovery (nur in KeePassXC), YubiKey (zum Bearbeiten) und ein eigener Host-Schlüssel (zum Booten).
Einrichtung und Beispiele in [secrets/README.md](secrets/README.md), deklariert werden sie in
`modules/secrets.nix`. Bearbeiten unter NixOS: `secrets` (YubiKey berühren).

## Backup

restic sichert `~/Documents` täglich auf eine externe Platte, verschlüsselt und mit
Versionen (7 Tage, 4 Wochen, 12 Monate). Einstellungen: `my.backup` in `hosts/desktop/default.nix`.

Einrichtung (einmalig):

1. Externe Platte mit dem Dateisystem-Label **`Backup`** formatieren (z. B. ext4 oder exFAT).
2. In `secrets.yaml` ein langes Zufallspasswort unter `restic/password` eintragen
   (siehe [secrets/README.md](secrets/README.md)), danach `rebuild`. Solange `secrets.yaml`
   fehlt, bleibt das Backup aus und der Build zeigt eine Warnung.
3. Das Passwort **zusätzlich außerhalb des Rechners** aufbewahren, z. B. ausgedruckt.
   Liegt die KeePassXC-Datenbank selbst in `~/Documents`, steckt sie sonst nur im Backup,
   das ohne das Passwort nicht aufgeht.

Ablauf: Platte einstecken und in PCManFM öffnen (sie wird unter `/run/media/<user>/Backup`
eingehängt). Der tägliche Lauf startet nur, wenn sie eingehängt ist, sonst wird er übersprungen.
Beim ersten Lauf legt restic das Repository selbst an.

| Befehl | Wirkung |
|---|---|
| `sudo systemctl start restic-backups-documents` | Backup sofort starten |
| `journalctl -u restic-backups-documents` | Protokoll (lief es? Fehler?) |
| `sudo restic -r /run/media/$USER/Backup/restic --password-file /run/secrets/restic/password snapshots` | Gesicherte Stände anzeigen |
| `… restore latest --target /tmp/restore` | Letzten Stand nach `/tmp/restore` zurückholen |

## USBGuard

Neu eingesteckte USB-Geräte werden blockiert, bis du sie freigibst. Das schützt vor
manipulierten Sticks und Kabeln, die sich z. B. als Tastatur ausgeben. Blockiert USBGuard ein
Gerät, kommt eine Benachrichtigung. Geräte, die beim Booten schon stecken, sind erlaubt, damit du
dich nicht aussperrst.

**Einmalig nach der Installation**: alle eigenen Geräte einstecken (Tastatur, Maus, Headset,
**YubiKey**, **Backup-Platte** …), dann:

```sh
sudo usbguard generate-policy | sudo tee /var/lib/usbguard/rules.conf
sudo systemctl restart usbguard
```

Danach sind genau diese Geräte auch beim erneuten Einstecken erlaubt. Geräte ohne Seriennummer
(oft Tastatur und Maus) gelten dabei nur am selben USB-Anschluss. An einem anderen Anschluss
einmal mit `allow-device -p` freigeben.
Optional strenger: in `modules/security.nix` `presentDevicePolicy = "apply-policy"` setzen. Dann
gelten die Regeln auch beim Booten, und ein heimlich angestecktes Gerät kommt auch nach einem
Neustart nicht durch.

| Befehl | Wirkung |
|---|---|
| `usbguard list-devices` | Alle Geräte mit Nummer und Status (`allow` / `block`) |
| `sudo usbguard allow-device <nr>` | Gerät bis zum Abziehen erlauben |
| `sudo usbguard allow-device -p <nr>` | Gerät dauerhaft erlauben (landet in `rules.conf`) |
| `sudo usbguard block-device <nr>` | Gerät wieder sperren |

Wenn ein Gerät nicht reagiert: `usbguard list-devices`, steht es auf `block`, mit `allow-device`
freigeben.

## VMs

virt-manager mit der Verbindung **„QEMU/KVM“** und dem Netz **„default“** (NAT). Nach außen
sehen VMs **nur deine Mullvad-IP** (`modules/virtualisation.nix`):

- **Kill-Switch:** Traffic aus VMs darf nur durch den Mullvad-Tunnel (`wg0-mullvad`). Ist
  Mullvad getrennt, haben VMs kein Netz. Heimnetz und Router sind für VMs nie erreichbar.
- **Gesperrte Netzwerkkarten:** Bridge, Macvtap, Usermode und Netze im Bridge-/Passthrough-Modus
  gehen am Host vorbei. libvirt startet solche VMs bzw. Netze nicht und meldet „blockiert“.
  Eigene Netze (z. B. ein isoliertes für Malware-Tests) funktionieren, solange ihre Bridge
  `virbr…` heißt (Standard).
- **DNS** der VMs läuft über den Host und folgt dessen Einstellung (Mullvad-DNS, wenn verbunden).
- **QEMU läuft als Benutzer `qemu-libvirtd`**, nicht als root. Für ISOs oder Images im
  Home-Ordner fragt virt-manager beim ersten Mal, ob es die Zugriffsrechte anpassen soll: „Ja“.

**Nicht abgedeckt** (am Kill-Switch vorbei, dagegen hilft nur Mullvads Lockdown-Modus –
standardmäßig an, siehe [Einmalig von Hand](#einmalig-von-hand)):

- VMs über die Verbindung „QEMU/KVM Benutzersitzung“ (`qemu:///session`) und direkt per
  `qemu-system-…` gestartete VMs.
- An die VM durchgereichte Netzwerkkarten: per PCI oder als USB-Netzwerkadapter über
  USB-Weiterleitung.

**Testen** in einer VM:

| Mullvad | `curl https://am.i.mullvad.net/connected` in der VM |
|---|---|
| verbunden | „You are connected to Mullvad …“ |
| getrennt | kein Internet (Zeitüberschreitung) |

Kein Netz trotz verbundenem Mullvad: auf dem Host `ip link | grep mullvad` prüfen. Heißt das
Interface nicht `wg0-mullvad`, in `modules/virtualisation.nix` `mullvadIf` anpassen. Was der
Kill-Switch verwirft, zeigen die Zähler in `sudo nft list table inet vm_killswitch`.

## company_vpn

WireGuard-Tunnel ins Firmennetz (nur `10.8.0.0/24` und `10.11.0.0/24`). Er läuft **nicht durch
Mullvad**, sondern direkt über die normale Verbindung, der Server sieht deine echte IP.
Einrichtung: `modules/network.nix`, Schlüssel und Gegenstelle: `company_vpn/…` in
`secrets/secrets.yaml`.

| Befehl | Wirkung |
|---|---|
| `sudo systemctl start wg-quick-company_vpn` | Verbinden (`stop` = trennen) |
| `sudo wg show company_vpn` | Status: steht „latest handshake“ da, ist die Verbindung aufgebaut |
| `sudo tcpdump -ni any udp port 31820` | Tunnelpakete müssen über die echte Netzwerkkarte (`wlp…`/`enp…`) gehen, nicht über `wg0-mullvad` |

Kein Handshake? Mullvads Firewall lässt den Tunnel nur durch, wenn Mullvads Split-Tunneling
läuft (dieselbe Technik wie `mullvad-exclude`). Prüfen:
`sudo nft list ruleset | grep -c 'ct mark 0x00000f41'`. Ergibt das `0`, läuft es nicht, den
Grund zeigt `journalctl -u mullvad-daemon | grep -i split`.
