# nixos-conf

NixOS-Desktop mit **Hyprland**, durchgehend im Farbschema **[Rosé Pine](https://rosepinetheme.com/palette/)**.
Flake + Home Manager, nixpkgs-unstable.

## Inhalt

| Bereich | Was |
|---|---|
| Desktop | Hyprland (Lua-Config), Plymouth (Passwortabfrage beim Booten), greetd + tuigreet, Waybar, [Kontrollzentrum](#kontrollzentrum) (eww), Fuzzel, Mako, hyprlock, hypridle, hyprpaper, hyprpolkitagent, Power-Menü, Nachtlicht (hyprsunset) |
| Apps | Brave, Mullvad Browser, KeePassXC, VeraCrypt, Signal, Element, Vesktop (Vencord), AyuGram, MEGAcmd, Claude Code, VS Code, OBS Studio, GNOME Text Editor (`$EDITOR`) |
| Sicherheit | Secure Boot (lanzaboote), USBGuard, RAM-Verschlüsselung (AMD SME), IOMMU streng gegen DMA-Angriffe, LUKS-Schlüssel beim Ausschalten gelöscht, Ruhezustand (Hibernation) aus, gehärteter Kernel (`modules/hardening/kernel.nix`, `dmesg` nur mit sudo, kein io_uring), Vesktop und AyuGram in einer [Sandbox](#sandbox-vesktop-ayugram), [Hyprland-Berechtigungen](#hyprland-berechtigungen) für Bildschirmaufnahmen, [Kamera und Mikrofon](#kamera--mikrofon) per Klick sperren, MAC-Randomisierung und kein Rechnername per DHCP, Mullvad verbindet beim Booten, MEGAcmd-Dienste eingeschränkt, [Erinnerung an Updates](#alltag). Hintergrund: [README-Security.md](README-Security.md) |
| Spuren | Logs, Verläufe, `/tmp`, Swap und Vorschaubilder nur im RAM, Log-Archiv verschlüsselt zu MEGA, Notabschaltung (Tastenkürzel, USB bei gesperrtem Bildschirm, falsche Passwörter oder Duress-Passwort am Sperrbildschirm, optional mit LUKS-Nuke), automatisch sperren und herunterfahren, Metadaten entfernen (mat2) |
| Dateien & Medien | PCManFM (Favoriten: Downloads, Pictures, Videos, Documents, Projects, VirtualMachines), xarchiver (+ unrar), imv (Bilder), zathura (PDF), mpv, mat2 |
| Terminal | Ghostty (Ersatz: foot), zsh + Starship, sudo-Abfrage im Starship-Stil (Sterne beim Tippen), fzf, fzf-tab, eza, zoxide, bat, btop, htop, ripgrep, fd, git, gh, fastfetch (Alias `neofetch`) |
| Entwicklung | Rust (cargo, rustc, clippy, rustfmt, rust-analyzer), Node.js + npm, TypeScript, tsx, nodemon, pnpm, ESLint, Prettier, Python + uv + ruff, direnv + nix-direnv, nix-ld |
| Container | Docker rootless (Engine + CLI, compose, buildx) |
| YubiKey & GnuPG | pcscd, ykman, Yubico Authenticator, age-plugin-yubikey, GnuPG + Agent |
| Netzwerk | NetworkManager, Cloudflare-DNS (IPv4/IPv6, DNS-over-TLS), Mullvad VPN, WireGuard, nmap, whois, dig, mtr, traceroute, iperf3, tcpdump, Wireshark, bandwhich |
| VMs | QEMU/KVM, libvirt, virt-manager, swtpm (TPM für Windows 11), Mullvad-Kill-Switch, QEMU ohne root |
| Gaming | Steam, Proton-GE, GameMode, Gamescope, MangoHud |
| Verschlüsselung | age, sops-nix, VeraCrypt |
| Backup | restic: `~/Documents` täglich, gespiegelt nach MEGA (MEGAcmd) |

Gaming, VMs, Entwicklung, Docker und einzelne Apps lassen sich pro Rechner abwählen:
[Optionale Programme](#optionale-programme).

## Struktur

```
flake.nix                  Einstiegspunkt – Benutzername & Hostname hier
README-Security.md         Angriffe mit Zugriff auf den Rechner: DMA, Kaltstart
scripts/install.sh         Installieren: optionale Programme wählen, dann nixos-rebuild
scripts/hardware-config.sh Hardware-Config + Verschlüsselung nach der Installation übernehmen
theme/rose-pine.nix        Farbpalette – alle Farben kommen von hier
theme/wallpapers.nix       Hintergrundbilder: Desktop (wechselt alle 30 min) und Passwortabfrage beim Booten
hosts/desktop/             Rechner-spezifisch (GPU, Hardware, stateVersion)
  features.nix             Auswahl der optionalen Programme und VM-Software (schreibt scripts/install.sh)
modules/                   System (NixOS), default.nix bindet alles ein
  features.nix             Schalter für optionale Programme (Gaming, VMs …)
  system/                  Grundsystem
    core.nix               Nix, Sprache, Benutzer, sudo-Abfrage in Farbe, Firmware, zram
    desktop.nix            Hyprland, Login, Audio, Schlüsselbund, Schriften
    gpu.nix                Treiber für amd / nvidia / intel
    yubikey.nix            YubiKey (pcscd, udev, Tools)
    vm-guest.nix           Gast-Werkzeuge, wenn der Rechner eine VM ist (Zwischenablage, Auflösung;
                           + vm-guest/: Hyprland-Fix für VMware/VirtualBox)
  boot/
    loader.nix             systemd-boot
    secureboot.nix         Secure Boot (lanzaboote)
    splash.nix             Passwortabfrage beim Booten (Plymouth) in Rosé-Pine-Farben
  network/
    base.nix               NetworkManager, MAC-Randomisierung, lokale Namen, Firewall
    dns.nix                Cloudflare-DNS, nur verschlüsselt (DNS-over-TLS)
  vpn/
    mullvad.nix            Mullvad: verbindet beim Booten, Lockdown-Modus, Multihop
    company-vpn.nix        WireGuard company_vpn, an Mullvad vorbei
  security/
    secrets.nix            sops-nix – hier Secrets deklarieren, Benutzer-Passwörter
    usbguard.nix           USBGuard + Benachrichtigungen
    emergency.nix          Notabschaltung
    usb-lock-guard.nix     USB-Wächter
    lockscreen-guard.nix   Sperrbildschirm-Wächter, Duress-Passwort, LUKS-Nuke
    sandbox.nix            Vesktop und AyuGram in einer Sandbox (+ sandbox/: Starter, Wayland-Kontext, Netz-Sperre)
    camera-mic.nix         Kamera- und Mikrofon-Schalter (Kontrollzentrum, `kamera`, `mikrofon`)
  hardening/
    kernel.nix             Kernel: Adressen und dmesg verborgen, kein BPF für Benutzer, kein io_uring, seltene Module gesperrt
    memory.nix             Ruhezustand aus, ptrace, init_on_free, RAM-Verschlüsselung, IOMMU gegen DMA
    luks-wipe.nix          LUKS-Schlüssel beim Ausschalten löschen
    traces.nix             Logs, Verläufe, /tmp, Swap nur im RAM, keine Coredumps
  services/
    mega.nix               MEGA-Ordner für Backup und Log-Archiv, Einschränkungen der MEGAcmd-Dienste
    backup.nix             restic-Backup, Spiegel nach MEGA
    log-archive.nix        Logs beim Herunterfahren verschlüsselt zu MEGA
    update-reminder.nix    Erinnerung beim Anmelden, wenn der Paketstand alt ist
  programs/
    apps.nix               Anwendungen
    brave.nix              Brave-Richtlinien + Erweiterungen
    gaming.nix             Steam & Co.
    dev.nix                Docker (rootless), nix-ld
    vms.nix                QEMU / libvirt, Mullvad-Kill-Switch für VMs
  tools/
    cli.nix                git, curl, ripgrep, fd, htop, btop …
    network.nix            Netzwerk-Tools: nmap, dig, mtr, tcpdump, Wireshark …
home/                      Benutzer (Home Manager)
  hyprland/hyprland.lua    Hyprland-Config (Tastenkürzel, Monitore, Regeln, Berechtigungen)
  hyprland/default.nix     hyprlock, hypridle, hyprpaper, Nachtlicht
  editor.nix               GNOME Text Editor + Farbschema, $EDITOR
  powermenu.nix            Power-Menü (Super+Escape)
  settings.nix             Einstellungen zum Klicken (Super+I), Netzwerk-Symbol im Tray
  kontrollzentrum/         Zahnrad-Menü in der Waybar (Super+A): eww-Oberfläche + Skript
  dev.nix                  Rust, Node.js/TypeScript, Python, direnv
  desktop-tools.nix        Launcher, Benachrichtigungen, Archive, Bilder, PDF, Standard-Apps, mat2
  default.nix              Home-Manager-Einstieg, Favoriten in PCManFM
  gpg.nix                  GnuPG + Agent
  traces.nix               Vorschaubilder, "Zuletzt verwendet", KeePassXC-Zustand
  terminal.nix             Ghostty, Ersatz-Terminal foot, zsh, Starship-Prompt, fzf, eza, zoxide, fastfetch
  waybar.nix, theme.nix, vscode.nix, …
secrets/                   verschlüsselte Secrets (siehe secrets/README.md)
```

## Vor der Installation anpassen

1. `flake.nix` → `username` und `hostname`
2. `hosts/desktop/default.nix` → `my.gpu` (`"amd"`, `"nvidia"` oder `"intel"`)
3. `home/git.nix` → Name und E-Mail für Git
4. `hosts/desktop/default.nix` → `my.mega.folder` (MEGA-Ordner für Backup und Logs, siehe [Backup](#backup))

## Installation

1. **NixOS installieren** mit dem grafischen ISO-Installer:
   - Benutzername = `username` aus `flake.nix`
   - Desktop: **„No desktop“**
   - Partitionen: „Festplatte löschen“ + **„System verschlüsseln“** (Full-Disk-Encryption, LUKS)
     und **„Kein Swap“**. Swap übernimmt zram im RAM (siehe [Spuren & Notfall](#spuren--notfall));
     verschlüsselter Swap auf der Platte bräuchte einen Schlüssel, der unverschlüsselt auf der
     Boot-Partition läge. Hat der Installer trotzdem Swap oder ein Keyfile angelegt, sagt das
     Skript in Schritt 3, was zu tun ist.
2. Nach dem Neustart das Repo holen:
   ```sh
   nix-shell -p git
   git clone https://github.com/D-Amphetamine1945/nixos-conf.git ~/nixos-conf
   cd ~/nixos-conf
   ```
3. **Installieren** (ohne sudo starten, es fragt selbst):
   ```sh
   bash scripts/install.sh
   ```
   Das Skript
   - erzeugt die Hardware-Config (`scripts/hardware-config.sh`, Details unten),
   - fragt, welche [optionalen Programme](#optionale-programme) du willst (Gaming, VMs …),
   - fragt, ob der Rechner eine VM ist (erkennt VMware, VirtualBox, QEMU, Hyper-V und schlägt
     es vor). Dann kommen die Gast-Werkzeuge dazu: Zwischenablage mit dem Host, Auflösung
     passend zum VM-Fenster (`modules/system/vm-guest.nix`). In VMware und VirtualBox kommt ein
     kleiner Fix für Hyprland dazu, ohne den dort jedes Programm abstürzt, das auf der
     Grafikkarte zeichnet (Ghostty, Hintergrundbild, AyuGram …),
   - meldet neue Dateien bei Git an (Flakes sehen nur Dateien, die Git kennt),
   - baut das System und schaltet um (`nixos-rebuild switch`).

   Der erste Build dauert ein paar Minuten länger: lanzaboote (Secure Boot) und VeraCrypt werden
   kompiliert (VeraCrypt ist nicht frei lizenziert und liegt deshalb nicht im Binary-Cache).

   **Hardware-Config:** Das Skript ersetzt den Platzhalter, erkennt die Hardware
   (`nixos-generate-config`) und ergänzt, was der Installer bei „System verschlüsseln“ nur in
   seine eigene `/etc/nixos/configuration.nix` schreibt:
   - die LUKS-Zeile der Systempartition (`boot.initrd.luks.devices."luks-…"`). Ohne sie fragt
     das System beim Booten nicht nach dem Passwort und startet nicht.
   - `boot.loader.efi.efiSysMountPoint`, falls die EFI-Partition unter `/boot/efi` hängt.
   - `system.stateVersion` in `hosts/desktop/default.nix`.

   Bewusst **nicht** übernommen: Keyfiles (`boot.initrd.secrets`) und verschlüsselter Swap. Ein
   Keyfile läge unverschlüsselt auf der Boot-Partition. Öffnet ein Keyfile des Installers die
   Systempartition, warnt das Skript und zeigt den Befehl, um es zu entfernen. Es zeigt am Ende,
   was es eingetragen hat. Neu erzeugen (z. B. nach neuer Hardware): `bash scripts/hardware-config.sh`.
4. Neustarten → Login über tuigreet → Hyprland startet.
5. **USBGuard-Regeln erzeugen**, solange alle eigenen USB-Geräte stecken (siehe [USBGuard](#usbguard)).
6. **Secure Boot einschalten** (siehe [Secure Boot](#secure-boot)).

## Optionale Programme

Diese Programme kann jeder Rechner einzeln abwählen. Standard: alle an.

| Schalter | Was | Größe (grob) |
|---|---|---|
| `gaming` | Steam, Proton-GE, GameMode, Gamescope, MangoHud, 32-Bit-Grafiktreiber | mehrere GB |
| `vms` | QEMU/KVM, libvirt, virt-manager, Kill-Switch | ca. 1 GB |
| `dev` | Rust, Node.js/TypeScript, Python, direnv | ca. 1–2 GB |
| `docker` | Docker rootless | ca. 0,3 GB |
| `vscode`, `claudeCode`, `obs` | VS Code, Claude Code, OBS Studio | je 0,2–0,5 GB |
| `signal`, `element`, `vesktop`, `ayugram` | Signal, Element, Vesktop (Discord), AyuGram (Telegram); die letzten beiden in einer [Sandbox](#sandbox-vesktop-ayugram) | je 0,2–0,4 GB |
| `mullvadBrowser` | Mullvad Browser | ca. 0,3 GB |

Auswahl ändern: `bash scripts/install.sh` fragt jeden Schalter ab (Enter behält die bisherige
Auswahl) und baut danach neu. Die Auswahl steht in `hosts/desktop/features.nix`, dort geht es
auch von Hand (`true`/`false`, dann `rebuild`).

| Aufruf | Wirkung |
|---|---|
| `bash scripts/install.sh` | fragen, bauen, umschalten |
| `bash scripts/install.sh -y` | ohne Fragen mit der bisherigen Auswahl |
| `bash scripts/install.sh boot` | erst beim nächsten Start umschalten (auch `test`, `build`, `dry-build`) |
| `bash scripts/install.sh -- --show-trace` | alles nach `--` geht an `nixos-rebuild` |

Abgeschaltete Programme belegen weiter Platz, solange ältere Generationen sie enthalten. Die
löscht `nh clean` nach 14 Tagen. Sofort freigeben: `nh clean all --keep 1` (danach gibt es kein
Zurück zu älteren Generationen).

Neuer Schalter: in `modules/features.nix` anlegen, im Modul mit `lib.mkIf` nutzen und in
`scripts/install.sh` in die Liste `features` eintragen.

## Alltag

| Befehl | Wirkung |
|---|---|
| `rebuild` | Config anwenden (`nh os switch`) |
| `bash scripts/install.sh` | [Optionale Programme](#optionale-programme) an-/abschalten und anwenden |
| `update` | Pakete aktualisieren (flake.lock) und anwenden. Ist der Paketstand älter als 14 Tage, erinnert eine Benachrichtigung beim Anmelden daran (`my.updateReminder.days`) |
| `nh clean all` | Alte Generationen löschen (läuft auch automatisch) |
| `sudo nixos-rebuild switch --rollback` | Vorherige Generation (alternativ im Bootmenü wählen: steht nur 1 s, beim Start eine Pfeiltaste drücken, dann bleibt es stehen) |
| `fwupdmgr update` | Firmware-Updates |
| `edit datei.txt` | Datei im Texteditor öffnen (auch `$EDITOR`; ohne Desktop: nano) |
| `sudo dumpcap -i <interface> -w - \| wireshark -k -i -` | Netzverkehr in Wireshark mitschneiden. Dein Benutzer ist bewusst nicht in der Gruppe `wireshark`: Die erlaubt jedem Programm unter deinem Benutzer, allen Verkehr mitzulesen (`modules/tools/network.nix`) |
| `kamera an\|aus`, `mikrofon an\|aus` | [Kamera & Mikrofon](#kamera--mikrofon), auch per Klick im [Kontrollzentrum](#kontrollzentrum) |
| `mat2 datei.jpg` | Metadaten entfernen, legt `datei.cleaned.jpg` an (in PCManFM: Rechtsklick → „Metadaten entfernen“ bzw. „… anzeigen“) |

In der Shell (zsh):

| Eingabe | Wirkung |
|---|---|
| `Strg + R` | Verlauf durchsuchen (fzf) |
| `Strg + T` / `Alt + C` | Datei einfügen / in Ordner wechseln (fzf) |
| `Tab` | Vervollständigung als durchsuchbare Liste mit Vorschau (fzf-tab) |
| `↑` / `↓` | Frühere Befehle, die so anfangen wie das Getippte |
| `→` | Grauen Vorschlag aus dem Verlauf übernehmen |
| `cd teil` | Springt in einen schon besuchten Ordner, dessen Name `teil` enthält (zoxide) |
| `ll`, `lt`, `cat` | Liste mit Symbolen und Git-Status, Baum, Datei mit Syntaxfarben (eza, bat) |

Waybar zeigt rechts in einer Kapsel CPU, RAM und die Belegung der Systemplatte (ab 80 % gelb, ab
90 % rot). Ein Klick auf die Platte öffnet gdu: Was belegt wie viel Platz (Enter = Ordner öffnen,
`d` = löschen, `q` = Ende). Die IP-Adresse steht im Tooltip des Netzwerk-Symbols. Das Zahnrad
öffnet das [Kontrollzentrum](#kontrollzentrum).

PCManFM zeigt links als Favoriten Downloads, Pictures, Videos, Documents, Projects und
VirtualMachines (fehlende Ordner werden angelegt, Liste in `home/default.nix`). Per Klick
hinzugefügte Lesezeichen bleiben erhalten.

Neben der Uhr steht das Wetter (Open-Meteo), Vorhersage für drei Tage im Tooltip. Der Ort steht
verschlüsselt in `secrets.yaml` unter `weather/location` (`"Ort, Land"`), ändern mit `secrets`
und `rebuild` ([secrets/README.md](secrets/README.md)).

Beim Öffnen eines Terminals zeigt fastfetch eine Systemübersicht. Abschalten: in
`home/terminal.nix` den letzten Block von `initContent` löschen.

## Tastenkürzel (Super = Windows-Taste)

| Taste | Aktion |
|---|---|
| `Super + Enter` | Terminal (Ghostty) |
| `Super + Shift + Enter` | Ersatz-Terminal (foot), falls Ghostty nicht startet |
| `Super + Leertaste` | App-Starter (Fuzzel) |
| `Super + I` | Einstellungen: Bildschirme, Ton, Netzwerk & WLAN, VPN |
| `Super + A` | [Kontrollzentrum](#kontrollzentrum) auf/zu (auch Zahnrad in der Waybar) |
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
| `Super + Strg + Alt + Escape` | **Notabschaltung**: sofort aus, auch auf dem Sperrbildschirm (siehe [Spuren & Notfall](#spuren--notfall)) |

## Einmalig von Hand

Diese Einstellungen lassen sich nicht deklarativ setzen:

- **Brave** (Rest per Richtlinie, prüfen unter `brave://policy`):
  - Shields → „Tracker & Werbung blockieren“ auf **Aggressiv**
  - Einstellungen → Datenschutz → **„Do Not Track“** an
  - Optional: Darstellung → Design **GTK**, damit Brave die Rosé-Pine-Farben übernimmt
  - Schon per Richtlinie gesetzt, u. a.: nur die Erweiterungen aus `modules/programs/brave.nix` (weitere
    lassen sich nicht installieren, ID dort eintragen) und nur HTTPS (`http://`-Seiten erst nach
    einer Warnung)
- **KeePassXC** → Einstellungen → Allgemein → Benutzeroberfläche → Design **„Klassisch“** (dann gelten die Rosé-Pine-Farben aus Qt)
- **Mullvad VPN** → nichts zu tun, wenn die Kontonummer in `secrets.yaml` unter
  `mullvad/account` steht: Mullvad meldet sich beim Booten selbst an und verbindet sich, noch
  vor dem Login (App über das VPN-Symbol in der Waybar). Standard bei jedem Start:
  **Lockdown-Modus** (ohne VPN gar kein Internet) und **Multihop** (Frankfurt → zufälliger
  Ausgang). Änderungen in der App gelten bis zum Neustart (`modules/vpn/mullvad.nix`).
  WLAN mit Login-Seite: `mullvad lockdown-mode set off` (oder Schalter „VPN-Sperre“ im
  [Kontrollzentrum](#kontrollzentrum)), im Browser anmelden, Mullvad verbinden, dann wieder
  `mullvad lockdown-mode set on`.
- **Monitore**: werden samt Auflösung automatisch erkannt. Anders einstellen per Klick: `Super + I` → Bildschirme
  (speichert nach `~/.config/hypr/monitors.lua`), oder fest in `home/hyprland/hyprland.lua` (Namen: `hyprctl monitors`)

Eigene Themes ohne Nix-Anbindung: Vesktop, AyuGram, Steam, Signal.

## DNS

Systemweit **Cloudflare** (`1.1.1.1`, `1.0.0.1`, `2606:4700:4700::1111`, `2606:4700:4700::1001`)
über systemd-resolved, **ausschließlich verschlüsselt** (DNS-over-TLS mit Zertifikatsprüfung,
kein Rückfall auf Klartext). In Netzen, die Port 853 blocken (manche Hotel-/Bahn-WLANs mit
Login-Seite), gibt es dadurch kein DNS. Dann Mullvad verbinden. DNS vom Router wird ignoriert;
lokale Namen stehen deshalb fest in `networking.hosts` (`modules/network/base.nix`),
z. B. `fritz.box` → `192.168.178.1`.
Ist Mullvad verbunden, nutzt das System Mullvads DNS. Brave nutzt kein eigenes
DNS-over-HTTPS, sondern den DNS des Systems, also bei verbundenem Mullvad dessen DNS im Tunnel.
Sonst sähe Cloudflare jede Domain, die du im Browser aufrufst.

Prüfen: `resolvectl status` (Zeile `DNSOverTLS` bzw. `+DNSOverTLS`). Nach dem ersten
Rebuild einmal **mit verbundenem Mullvad** testen, ob `dig example.com` antwortet.

## Netzwerk-Kennungen

Fremde Netze (Hotel, Uni, Café) sollen dich nicht wiedererkennen (`modules/network/base.nix`):

- **MAC-Adresse:** im WLAN bei jeder Verbindung zufällig, am Kabel pro Netz fest, aber nie die echte.
- **DHCP:** Der Rechnername geht nicht an den DHCP-Server. Die DHCP-Kennung folgt der zufälligen
  MAC, bei IPv6 gibt es eine Kennung pro Netz statt einer für den ganzen Rechner.
- **IPv6:** nach außen wechselnde Adressen (Privacy Extensions).

Gilt für alle Verbindungen, die diese Werte nicht selbst festlegen. Prüfen, ob beim Verbinden
noch ein Name mitgeht: `sudo tcpdump -ni any -vv port 67 or port 68 | grep -i hostname`, dann
WLAN trennen und neu verbinden. Es darf nichts erscheinen.

## Entwicklung

- `cargo install …` landet in `~/.cargo/bin`, `npm install -g …` in `~/.npm-global` (beides im PATH).
  Diese Ordner und `~/.local/bin` stehen am **Ende** des PATH: Jedes Programm unter deinem
  Benutzer kann dort Dateien ablegen, vorne könnte z. B. ein falsches `sudo` dein Passwort
  abgreifen. Gibt es einen Befehl auch im System, gilt deshalb der aus dem System.
- Python: `python`, `pip`, `python -m venv` und `pip install --user` funktionieren wie gewohnt,
  auch Pakete mit kompilierten Teilen (numpy, pandas, torch …). Dahinter steckt das Python von uv,
  das über nix-ld läuft; beim ersten Aufruf lädt uv es herunter. Andere Version:
  `uv python install 3.12` (dann `python3.12`).
  - Projekte: `uv init`, `uv add requests`, `uv run …` (legt die venv selbst an)
  - Programme wie bei pipx: `pipx install black` (Alias für `uv tool`, landet in `~/.local/bin`)
  - Global mit `pip install` Installiertes geht bei einem Python-Update verloren. Für Dauerhaftes
    `pipx` oder eine venv nehmen.
- Bibliotheken für Projekte (openssl, Python-Pakete …) nicht global installieren, sondern pro
  Projekt: `flake.nix` mit `devShells` + `.envrc` mit `use flake` → `direnv allow`.
- Docker läuft **rootless**: Der Daemon gehört deinem Benutzer (`systemctl --user status docker`),
  es gibt keine Gruppe `docker` mit faktischen Root-Rechten. Ports unter 1024 lassen sich nicht
  direkt freigeben (`-p 8080:80` statt `-p 80:80`). Container-Traffic läuft als normaler
  Benutzer-Prozess und damit auch durch den Mullvad-Tunnel.

## Secrets

Passwörter, Schlüssel und Tokens verschlüsselt im Repo (sops + age). Schlüssel: Recovery (nur in
KeePassXC), YubiKey (zum Bearbeiten), DEV (Windows-PC) und ein eigener Host-Schlüssel (zum Booten).
Dazu kommt der Log-Schlüssel, der nur das [Log-Archiv](#log-archiv) verschlüsselt.
Einrichtung und Beispiele in [secrets/README.md](secrets/README.md), deklariert werden sie in
`modules/security/secrets.nix`. Bearbeiten unter NixOS: `secrets` (YubiKey berühren).

## Backup

restic sichert `~/Documents` täglich, verschlüsselt und mit Versionen (7 Tage, 4 Wochen,
12 Monate), nach `/var/lib/restic/documents` auf der Systemplatte. Nach jedem erfolgreichen
Lauf wird das Repository nach MEGA gespiegelt (`modules/services/backup.nix`). MEGA bekommt nur, was
restic schon verschlüsselt hat.

Dokumente und [Log-Archiv](#log-archiv) liegen im selben MEGA-Ordner, `my.mega.folder` in
`hosts/desktop/default.nix` (Standard `/Backups/<hostname>`):

```
/Backups/nixbox/documents/   restic-Repository
/Backups/nixbox/logs/        Log-Archive
```

Einrichtung (einmalig):

1. In `secrets.yaml` ein langes Zufallspasswort unter `restic/password` und die MEGA-Session
   unter `mega/session` eintragen (siehe [secrets/README.md](secrets/README.md)), danach
   `rebuild`. Solange `secrets.yaml` fehlt, bleibt das Backup aus und der Build zeigt eine Warnung.
2. Das restic-Passwort **zusätzlich außerhalb des Rechners** aufbewahren, z. B. ausgedruckt.
   Liegt die KeePassXC-Datenbank selbst in `~/Documents`, steckt sie sonst nur im Backup,
   das ohne das Passwort nicht aufgeht.

Beim ersten Lauf legt restic das Repository selbst an, und alles wird hochgeladen. Danach gehen
nur noch neue Dateien zu MEGA, und was restic beim Aufräumen löscht, wird auch dort gelöscht.
Klappt der Upload nicht (offline, Mullvad getrennt), holt der nächste Lauf ihn nach.

**Schutzbremse:** Fehlt lokal plötzlich mehr als die Hälfte der Dateien (Repository gelöscht
oder beschädigt), löscht der Spiegel bei MEGA nichts und meldet einen Fehler
(`journalctl -u restic-mega-mirror`). Das kann auch nach einem sehr großen Aufräumen passieren:
Ist lokal alles in Ordnung (`restic check`), den Spiegel einmal von Hand starten. Läuft er wieder
in die Bremse, die übrigen Dateien im MEGA-Webinterface löschen.

| Befehl | Wirkung |
|---|---|
| `sudo systemctl start restic-backups-documents` | Backup sofort starten (spiegelt danach nach MEGA) |
| `journalctl -u restic-backups-documents -u restic-mega-mirror` | Protokoll (lief es? Fehler?) |
| `sudo systemctl start restic-mega-mirror` | Nur nach MEGA spiegeln |
| `sudo restic -r /var/lib/restic/documents --password-file /run/secrets/restic/password snapshots` | Gesicherte Stände anzeigen |
| `… restore latest --target ~/restore` | Letzten Stand nach `~/restore` zurückholen |

**Aus MEGA wiederherstellen** (z. B. nach einem Plattenschaden): erst herunterladen, dann wie
oben mit `-r ~/restore-repo/documents`. Nicht nach `/tmp`, das liegt im RAM.

```sh
mkdir ~/restore-repo
mega-cmd                                   # MEGAcmd-Shell, darin:
  login deine@mail.de                      #   fragt Passwort und ggf. 2FA-Code
  get /Backups/nixbox/documents /home/<benutzer>/restore-repo/
  logout                                   #   beendet nur diese neue Sitzung
restic -r ~/restore-repo/documents snapshots   # fragt nach dem restic-Passwort
```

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
Optional strenger: in `modules/security/usbguard.nix` `presentDevicePolicy = "apply-policy"` setzen. Dann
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

## Secure Boot

Mit Secure Boot startet die Firmware nur Bootloader und Kernel, die mit deinem eigenen Schlüssel
signiert sind (`modules/boot/secureboot.nix`, lanzaboote). Ohne könnte jemand mit kurzem Zugriff den
Kernel auf der unverschlüsselten Boot-Partition austauschen und beim nächsten Start dein
LUKS-Passwort mitlesen.

Einrichtung nach der Installation (einmalig):

1. Prüfen, ob die Schlüssel erzeugt und vorbereitet sind:
   ```sh
   sudo sbctl status              # "Installed: ✓ sbctl is installed"
   sudo ls /boot/loader/keys/auto # PK.auth  KEK.auth  db.auth (bzw. /boot/efi/loader/…)
   ```
   Fehlt etwas: `systemctl status generate-sb-keys prepare-sb-auto-enroll`.
2. Neustarten und ins BIOS/UEFI (meist `Entf` oder `F2`). Unter Secure Boot den **Setup Mode**
   herstellen. Der Punkt heißt je nach Hersteller auch „Reset to Setup Mode“, „Clear Secure Boot
   Keys“ oder „Delete all Secure Boot Variables“. Secure Boot selbst auf **Enabled**. Speichern.
3. Beim nächsten Start trägt systemd-boot deine Schlüssel und die von Microsoft in die Firmware
   ein und startet neu. Die Microsoft-Schlüssel braucht die Firmware mancher Grafikkarten und
   Mainboards, sonst bleibt der Bildschirm schwarz.
4. Prüfen: `bootctl status` zeigt `Secure Boot: enabled (user)`.
5. **BIOS-Passwort setzen.** Sonst kann jeder Secure Boot im BIOS einfach wieder ausschalten.

Startet danach nichts mehr: im BIOS Secure Boot ausschalten, dann startet der Rechner wie vorher.
Die Schlüssel liegen in `/var/lib/sbctl` auf der verschlüsselten Platte. Nach einer
Neuinstallation entstehen neue, dann die Schritte 2–4 wiederholen.

## Passwortabfrage beim Booten

Das LUKS-Passwort fragt Plymouth grafisch ab, im Stil des Sperrbildschirms
(`modules/boot/splash.nix`). Kernel-Meldungen erscheinen dabei nicht auf dem Bildschirm, im
Journal (`journalctl -b`) stehen sie weiterhin. `Esc` schaltet zwischen Bild und
Boot-Meldungen um. Die Tastaturbelegung ist dieselbe wie bei der Textabfrage vorher. Das
Hintergrundbild steht in `theme/wallpapers.nix` (`boot`); es landet verkleinert in der initrd.

Beim Herunterfahren bleibt Plymouth aus: Sein Prozess könnte die Systemplatte offen halten,
dann bliebe der LUKS-Schlüssel im RAM ([README-Security.md](README-Security.md#luks-schlüssel-beim-ausschalten-prüfen)).

Bleibt der Bildschirm beim Start schwarz oder erscheint kein Eingabefeld: im Bootmenü die
vorherige Generation wählen, dann in `hosts/desktop/default.nix` `my.bootSplash.enable = false;`
setzen. Danach fragt das System wieder als Textzeile.

## Sandbox (Vesktop, AyuGram)

Vesktop und AyuGram führen Code aus, den du nicht kontrollierst: die Discord-Web-App, Vencord,
Telegram-Mini-Apps. Beide laufen deshalb in einer Sandbox (`modules/security/sandbox.nix`). Ein
bösartiges Update bleibt in der App und kommt nicht an Signal, KeePassXC, SSH-/GPG-Schlüssel, den
Browser oder den Rest von `~`.

| Die App sieht | Die App sieht nicht |
|---|---|
| ihr eigenes Home: `~/.local/share/sandbox/<app>/home` | dein echtes Home, außer `~/Downloads` |
| `~/Downloads` (lesen und schreiben) | Schlüsselbund, ssh-agent, gpg-agent, Docker, Hyprland-Steuerung |
| das Internet (über Mullvad wie alles andere) | Dienste auf `localhost`, Heimnetz und Router, VMs |
| Ton und Mikrofon, Grafikkarte | andere Prozesse, X11, Bildschirminhalt, Zwischenablage im Hintergrund |
| Benachrichtigungen, Tray, Portale: Dateiauswahl, Links, Bildschirmfreigabe | systemd, Autostart, Barrierefreiheits-Bus (liest alle Fenster) |

- **Hochladen:** Datei nach `~/Downloads` legen oder per Zwischenablage einfügen. Die Dateiauswahl
  zeigt zwar alle Ordner, lesen kann die App aber nur die freigegebenen.
- **Links** öffnen sich im normalen Browser, **Bildschirm teilen** fragt wie gewohnt, was geteilt wird.
- **Webcam** ist aus. Einschalten und weitere Ordner freigeben: `hosts/desktop/default.nix`.
- **Vencord** kommt aus nixpkgs und lädt sich keine Updates mehr selbst (Vesktop wird dafür
  lokal gebaut, 1–2 min). Macht ein Discord-Update Vencord kaputt, bevor nixpkgs nachzieht:
  `my.vesktop.systemVencord = false;`. Dann holt Vesktop Vencord wieder selbst, weiter in der Sandbox.
- **Nach der Umstellung neu anmelden:** Die Apps starten mit leerem Home. Die alten Daten
  (`~/.config/vesktop`, `~/.local/share/AyuGramDesktop`) danach löschen, dort liegen Anmeldedaten.
- **Eigenes Netz:** Jede App bekommt ein eigenes Netz, das [pasta](https://passt.top) nur mit
  dem Internet verbindet. Eine gekaperte App kann so weder deinen Router noch Geräte im Heimnetz
  oder Entwicklungsserver auf `localhost` angreifen. Namen löst weiter der Resolver des Rechners
  auf (DNS-over-TLS bzw. Mullvad). Ohne IPv6.
- **Startet eine App nicht**, sagt eine Benachrichtigung, woran es liegt. Zum Eingrenzen
  `my.sandbox.network = "host";` setzen: Dann nutzt sie das Netz des Rechners wie früher.

Grenzen: Über PipeWire hört die App den gesamten Ton, nicht nur ihren eigenen. Telegram-Anrufe
laufen eher über Telegrams Server statt direkt zum Gegenüber (Discord macht das ohnehin immer).

## Hyprland-Berechtigungen

Ohne Rückfrage den Bildschirm aufnehmen dürfen nur drei Programme: grim (Screenshots mit der
Druck-Taste), hyprlock (unscharfes Bild hinter dem Sperrbildschirm) und das Portal. Über das
Portal laufen Bildschirmfreigaben in Brave, OBS oder Discord; es fragt selbst, was geteilt wird.
Will ein anderes Programm den Bildschirm, fragt Hyprland nach. Plugins lädt Hyprland gar nicht.
Die Liste steht in `home/hyprland/default.nix` (`trusted`), die Regeln in `hyprland.lua` unter
`BERECHTIGUNGEN`. Neue Regeln gelten erst nach dem nächsten Anmelden.

Grenzen: Das hält Programme auf, die einfach den Bildschirm abgreifen. Schadcode, der es gezielt
auf Hyprland abgesehen hat, kommt vorbei: Jedes Programm unter deinem Benutzer kann über
`hyprctl eval` Einstellungen ändern und die Prüfung abschalten, und Hyprland kann das nicht
sperren. Dasselbe geht über `~/.config/hypr/monitors.lua`, die beim Anmelden mitgeladen wird.
Vesktop und AyuGram in der [Sandbox](#sandbox-vesktop-ayugram) erreichen weder `hyprctl` noch die
Aufnahme-Schnittstellen.

## Kontrollzentrum

Klick aufs Zahnrad in der Waybar oder `Super + A`: Unter der Leiste klappt ein Menü auf
(`home/kontrollzentrum/`). Ein Klick daneben, aufs Zahnrad oder wieder `Super + A` schließt es.

| Teil | Was |
|---|---|
| Kopf | Einstellungen (wie `Super + I`), Sperren, Power-Menü |
| Kacheln | Kamera und Mikrofon ([Kamera & Mikrofon](#kamera--mikrofon)), VPN verbinden/trennen (Rechtsklick: Mullvad-App), Nicht stören (Benachrichtigungen unsichtbar, kritische kommen trotzdem) |
| Regler | Lautstärke, Mikrofon-Pegel, Wärme des Nachtlichts. Klick aufs Symbol: stumm bzw. aus |
| Schalter | Nachtlicht, Wach bleiben, VPN-Sperre |
| Medien | Was gerade läuft (Browser, mpv …), nur solange etwas läuft |
| Aktionen | Screenshot eines Bereichs in die Zwischenablage, Zwischenablage leeren, Monitore, Ton-Mixer, Netzwerk |

- **Nachtlicht** folgt sonst dem Zeitplan (20–7 Uhr, `home/hyprland/default.nix`). Ein Klick
  oder der Wärme-Regler gilt bis zum nächsten Wechsel, danach wieder der Zeitplan.
- **Wach bleiben** hält den Rechner wach: keine Sperre nach 5 min, kein Herunterfahren nach
  60 min. Solange es an ist, ist das Zahnrad gelb. Endet mit dem Abmelden.
- **VPN-Sperre** ist Mullvads Lockdown-Modus: ohne VPN kein Internet. Ausschalten z. B. für ein
  WLAN mit Login-Seite, danach wieder an. Nach jedem Neustart ist sie wieder an. Mit Sperre
  heißt „VPN trennen“: kein Internet, bis wieder verbunden ist.

Farben des Zahnrads: Akzent = offen, rot = Kamera oder Mikrofon in Benutzung, gelb = Wach
bleiben an. Neuer Schalter: Zustand und Befehl in `home/kontrollzentrum/kontrollzentrum.sh`
(`status`, `schalter`), ein `(schalter …)` in `home/kontrollzentrum/default.nix`. Fehler:
`journalctl --user -u kontrollzentrum`.

## Kamera & Mikrofon

Ein- und ausschalten über die Kacheln im [Kontrollzentrum](#kontrollzentrum)
(`modules/security/camera-mic.nix`), im Terminal mit `kamera an|aus` und `mikrofon an|aus`.
Ist eins davon gerade in Benutzung, wird das Zahnrad in der Waybar rot und die Kachel pulsiert;
welches Programm, steht auf der Kachel und im Tooltip des Zahnrads.

- **Kamera, hart:** Aus heißt, USBGuard sperrt jede Webcam als ganzes Gerät, auch ihr
  eingebautes Mikrofon. Für den Kernel ist sie dann nicht mehr da, kein Programm kommt heran.
  **Nach jedem Start ist sie aus.** Ausschalten geht ohne Passwort, Einschalten fragt danach:
  Schadcode unter deinem Benutzer kann sie so nicht heimlich einschalten. Als Kamera gilt jedes
  USB-Gerät mit Video-Schnittstelle, also auch HDMI-Capture-Karten. Einschalten gibt nur frei,
  was der Schalter selbst gesperrt hat: Ein unbekanntes Gerät, das USBGuard blockiert, bleibt
  blockiert ([USBGuard](#usbguard)).
- **Mikrofon, weich:** Aus heißt, alle Eingänge in PipeWire sind stumm, auch später angesteckte.
  Ein Dienst im Hintergrund (`mic-guard`) hält sie stumm, die Mikrofon-Taste der Tastatur hebt
  das nicht auf. Ein Programm unter deinem Benutzer könnte es aber: Ein Mikrofon am Onboard-Sound
  lässt sich nicht hart abschalten, ohne auch den Ton abzuschalten. Hart aus heißt: USB-Mikrofon
  abziehen bzw. Headset-Stecker raus. Nach dem Anmelden ist das Mikrofon an.
- **Einstellen** in `hosts/desktop/default.nix`: Kamera nach dem Start an
  (`my.cameraMic.cameraOffAtBoot = false;`), Mikrofon nach dem Anmelden stumm
  (`my.cameraMic.micOffAtLogin = true;`), ganz aus (`my.cameraMic.enable = false;`).

Beim Sperren der Kamera meldet USBGuard „blockiert“, das ist gewollt. „In Benutzung“ erkennt
bei der Kamera Programme, die sie direkt öffnen (Browser, Signal, Discord), beim Mikrofon jede
Aufnahme über PipeWire. Nutzt ein Programm die Kamera über PipeWire, erscheint es dort nicht.

## Spuren & Notfall

Was auf der Platte liegt, kann lesen, wer das LUKS-Passwort hat oder den laufenden Rechner in
die Hände bekommt. Deshalb landet dort möglichst wenig (`modules/hardening/traces.nix`, `home/traces.nix`).

**Nur im RAM**, beim Herunterfahren weg:

| Was | Wo |
|---|---|
| Systemlogs (Journal), Login-Zeiten | `/run/log/journal`, `/var/log` und `/var/lib/lastlog` (tmpfs) |
| Verläufe von zsh, bash, Python, less, Node | `/run/session-history/<benutzer>/`, gemeinsam für alle Terminals |
| Besuchte Ordner (zoxide, `cd teil`) | `$XDG_RUNTIME_DIR/zoxide` (RAM), weg nach dem Abmelden |
| `/tmp` | tmpfs (Nix baut in `/var/tmp`, sonst wäre der RAM schnell voll) |
| Swap | zram: komprimiert im RAM. Swap auf der Platte ist abgeschaltet |
| Vorschaubilder, KeePassXC-Zustand, Entwürfe des Texteditors | `/run/user/<id>/`, verlinkt aus `~/.cache` und `~/.local` |

**Gar nicht gespeichert:**

- Coredumps (Absturzabbilder mit dem Speicherinhalt des Programms).
- „Zuletzt verwendet“ in GTK-Programmen (Dateidialoge, PCManFM, Texteditor).
- Verlauf und Lesezeichen in zathura.
- In VS Code die Local History und Hot Exit. Ungespeicherte Änderungen: VS Code fragt beim
  Schließen, ob du speichern willst.
- Zugriffszeiten von Dateien (`noatime`).
- KeePassXC merkt sich keine Datenbanken und Schlüsseldateien. Es sperrt mit dem Bildschirm und
  nach 5 min, kopierte Passwörter verschwinden nach 10 s aus der Zwischenablage.

Was vor der Umstellung schon auf der Platte lag (Logs, `~/.zsh_history` …), wird beim nächsten
Start bzw. Login gelöscht. Auf einer SSD können gelöschte Daten noch eine Weile in freien Blöcken
stehen, aber verschlüsselt wie alles außer der Boot-Partition.

**Sperren und Herunterfahren** (`home/hyprland/default.nix`): nach 5 min ohne Eingabe sperren,
nach 5,5 min Bildschirm aus, nach 60 min herunterfahren (normal, mit Log-Archiv). Ein Programm,
das den Rechner wach hält (z. B. ein Video), hält auch das auf.

**Metadaten in geteilten Dateien:** Fotos, PDFs, Office-Dokumente, Audio und Video verraten oft
Kamera, GPS-Position, Autor oder Software. Vor dem Teilen in PCManFM Rechtsklick →
„Metadaten entfernen“: Daneben entsteht eine bereinigte Kopie (`bild.cleaned.jpg`), das Original
bleibt. „Metadaten anzeigen“ zeigt, was drinsteht. Im Terminal: `mat2 datei`, `mat2 --show datei`.

### Log-Archiv

Bei jedem normalen Herunterfahren und Neustart (`modules/services/log-archive.nix`) werden gesammelt:
Login-Zeiten (auch `sudo`), WLAN-Verbindungen, USB-Ereignisse und die Verläufe aus
`/run/session-history`. Das Ganze wird komprimiert (meist wenige KB), mit dem Log-Schlüssel
(`&logs` in `.sops.yaml`) verschlüsselt und nach MEGA in `logs/` neben das Dokumente-Backup
hochgeladen (`my.mega.folder`, siehe [Backup](#backup)). Voraussetzung: `mega/session` in
`secrets.yaml`.

- Klappt der Upload nicht (offline, Mullvad getrennt), bleibt die verschlüsselte Datei in
  `/var/lib/log-archive/outbox` und geht beim nächsten Herunterfahren mit.
- Das Herunterfahren dauert dadurch etwas länger. Im schlechtesten Fall, wenn MEGA nicht
  erreichbar ist, bis zu 2,5 Minuten.
- Notabschaltung und USB-Wächter überspringen das Archiv.

Lesen, z. B. unter NixOS: die Datei aus `/Backups/nixbox/logs/` herunterladen (MEGA-Webinterface
oder `get` in `mega-cmd`, siehe [Backup](#backup)). Dann den privaten Log-Schlüssel
(`AGE-SECRET-KEY-PQ-1…`) aus KeePassXC einfügen, er bleibt unsichtbar und landet nicht in einer
Datei:

```sh
read -rs K    # Schlüssel einfügen, Enter
mkdir logs && age -d -i <(echo "$K") 2026-12-09_22-15-03.tar.zst.age | tar --zstd -xf - -C logs
unset K
```

Darin: `info.txt` (Start/Ende), `logins.log`, `wifi.log`, `usb.log` und `history/`.

### Notabschaltung

`Super + Strg + Alt + Escape` (geht auch auf dem Sperrbildschirm), der USB-Wächter oder der
[Sperrbildschirm-Wächter](#sperrbildschirm-wächter): Der Rechner geht sofort aus. Alle Programme
werden beendet, die Platten ausgehängt und die LUKS-Schlüssel aus dem RAM gelöscht, auch der
der Systempartition. Das dauert wenige Sekunden. Ungespeichertes geht verloren, das Log-Archiv
entfällt.

**RAM:** Der Kernel überschreibt jeden freigegebenen Speicher sofort mit Nullen
(`init_on_free=1`). Beim Herunterfahren wird der Speicher aller Programme frei, Passwort-Datenbank,
Browser-Inhalte und Schlüssel sind danach also weg. Zum Schluss hängt systemd die Systempartition
aus einem kleinen System im RAM aus und schließt ihr LUKS-Gerät, dabei wird dessen Schlüssel
gelöscht. Gegen das Auslesen der RAM-Riegel direkt nach dem Ausschalten (Kaltstart-Angriff),
auch wenn jemand einfach den Strom abschaltet, hilft die RAM-Verschlüsselung. Die muss im BIOS
eingeschaltet werden: [README-Security.md → Kaltstart](README-Security.md#kaltstart-angriff-cold-boot).

### USB-Wächter

Wird bei gesperrtem Bildschirm ein USB-Gerät angesteckt oder abgezogen: Notabschaltung
(`modules/security/usb-lock-guard.nix`). Das richtet sich gegen Zugriff auf den laufenden Rechner, z. B. mit
einem Maus-Jiggler, der ihn wach hält, oder mit Forensik-Hardware. Das gilt auch für Geräte,
die USBGuard blockiert.

- **Vor dem Ein- oder Ausstecken entsperren:** Handy zum Laden, Backup-Platte, YubiKey.
- **Bereitschaft:** Beim Aufwachen melden sich alle Geräte neu an. Das zählt nicht, solange es
  dieselben Geräte am selben Anschluss sind wie vor dem Einschlafen. Ein neues Gerät löst auch
  dann aus.
- **Monitor mit USB-Hub** (Tastatur oder Maus am Monitor): Manche Monitore schalten den Hub ab,
  wenn der Bildschirm ausgeht, 5,5 min nach dem Sperren. Das löst die Notabschaltung aus.
  Testen: alles speichern, `Super + L`, 6 min warten.
- **Abschalten** bei Fehlalarmen: `my.usbLockGuard.enable = false;` in
  `hosts/desktop/default.nix`.

Ob der Wächter ausgelöst hat, lässt sich hinterher nicht sehen: Die Meldung steht nur im
Journal, und das ist nach der Notabschaltung weg.

Thunderbolt-/USB4-Geräte sieht der USB-Wächter nicht, siehe
[README-Security.md → DMA](README-Security.md#dma-angriff-über-thunderbolt--usb4).

### Sperrbildschirm-Wächter

Bei gesperrtem Bildschirm (`modules/security/lockscreen-guard.nix`):

- **5 falsche Passwörter:** Notabschaltung. Es zählen hyprlock und die Text-Konsolen
  (`Strg+Alt+F2` …) zusammen, denn die sind auch bei gesperrtem Bildschirm erreichbar. Nach dem
  Entsperren beginnt die nächste Sperre wieder bei 0. Leere Eingaben zählen nicht.
- **Duress-Passwort** (optional): ein zweites Passwort, das nicht entsperrt, sondern sofort
  ausschaltet. Für den Fall, dass dich jemand zwingt, den Rechner zu entsperren. hyprlock meldet
  ein falsches Passwort, Sekunden später ist der Rechner aus. Optional löscht es vorher die
  LUKS-Schlüssel ([LUKS-Nuke](#luks-nuke)).

Das richtige Passwort entsperrt immer, auch nach Fehlversuchen. Nicht gezählt werden falsche
Passwörter, solange der Bildschirm nicht gesperrt ist (`sudo`, Login nach dem Start).

**Duress-Passwort einrichten:**

1. Ein Passwort ausdenken, das sich von deinem Login-Passwort unterscheidet (ist es gleich,
   entsperrt es einfach). Hash erzeugen: `mkpasswd -m yescrypt`.
2. Hash in `secrets.yaml` unter `duress/password` eintragen
   ([secrets/README.md](secrets/README.md), Abschnitt 7).
3. In `hosts/desktop/default.nix` `my.lockscreenGuard.duress = true;` setzen, dann `rebuild`.
4. Testen: alles speichern, `Super + L`, Duress-Passwort eingeben. Der Rechner muss ausgehen.

Geprüft wird das Duress-Passwort von einem root-Dienst (`duress-check`), nur root kann seinen
Hash lesen. Jedes falsche Passwort bei gesperrtem Bildschirm braucht dadurch gut eine Sekunde
länger. Das bremst Schadcode, der das Duress-Passwort erraten will. Nach 50 Prüfungen seit dem
Start (10 × `maxAttempts`) geht der Rechner aus, ohne Nuke.

**Einstellen** in `hosts/desktop/default.nix`: Anzahl mit `my.lockscreenGuard.maxAttempts = 3;`,
abschalten mit `my.lockscreenGuard.enable = false;`. Wie beim USB-Wächter lässt sich hinterher
nicht sehen, ob er ausgelöst hat.

#### LUKS-Nuke

Mit `my.lockscreenGuard.nuke = true;` löscht das Duress-Passwort vor dem Abschalten alle
Schlüsselplätze jedes offenen LUKS-Geräts (`cryptsetup luksErase`). Danach lässt sich die Platte
**nie wieder entschlüsseln, auch nicht mit dem richtigen Passwort**. Erhalten bleibt nur, was
woanders liegt, z. B. das [Backup](#backup) bei MEGA.

- **Nur in einer VM mit Snapshot testen.** Auf dem echten Rechner ist ein Test das Ende der Daten.
- Das Duress-Passwort darf nicht leicht zu erraten sein (nicht `1234`): Wer es trifft, löscht
  deine Platte.
- Es greift nur am **laufenden, gesperrten** Rechner (hyprlock und Text-Konsolen). Bei der
  Passwortabfrage beim Booten gibt es keinen Nuke. Wer die ausgeschaltete Platte kopiert und dich
  dann nach dem Passwort fragt, tippt es in seine eigene Software.
- **SSD:** Der Controller verteilt Schreibzugriffe und kann alte Kopien des Headers im Flash
  behalten. Ein Labor, das die Speicherchips direkt ausliest, könnte damit und mit dem echten
  Passwort wieder an die Daten kommen.
- **Header-Backup** (optional): `sudo cryptsetup luksHeaderBackup /dev/<partition> --header-backup-file header.img`,
  getrennt vom Rechner aufbewahren. Damit und mit dem Passwort lässt sich die Platte nach einem
  Nuke wiederherstellen (`luksHeaderRestore`). Wer das Backup findet, braucht dann nur noch dein
  Passwort.
- Je nach Land und Lage kann es rechtliche Folgen haben, unter Zwang Daten zu vernichten.

## VMs

virt-manager mit der Verbindung **„QEMU/KVM“** und dem Netz **„default“** (NAT). Nach außen
sehen VMs **nur deine Mullvad-IP** (`modules/programs/vms.nix`):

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
Interface nicht `wg0-mullvad`, in `modules/programs/vms.nix` `mullvadIf` anpassen. Was der
Kill-Switch verwirft, zeigen die Zähler in `sudo nft list table inet vm_killswitch`.

## company_vpn

WireGuard-Tunnel ins Firmennetz (nur `10.8.0.0/24` und `10.11.0.0/24`). Er läuft **nicht durch
Mullvad**, sondern direkt über die normale Verbindung, der Server sieht deine echte IP.
Einrichtung: `modules/vpn/company-vpn.nix`, Schlüssel und Gegenstelle: `company_vpn/…` in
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
