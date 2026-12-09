# Sicherheit: Angriffe mit Zugriff auf den Rechner

Hier geht es um Angriffe, bei denen jemand den Rechner selbst in die Hände bekommt, solange er
läuft und gesperrt ist oder kurz nachdem er ausgeschaltet wurde. Zu jedem Angriff: wie er
abläuft, was die Config dagegen tut, was du im BIOS einstellen musst und wie du es prüfst.
Bedienung von Notabschaltung, USB- und Sperrbildschirm-Wächter:
[README → Spuren & Notfall](README.md#spuren--notfall).

| Angriff | Wann | Schutz |
|---|---|---|
| [DMA über Thunderbolt/USB4](#dma-angriff-über-thunderbolt--usb4) | Rechner läuft, gesperrt | BIOS: IOMMU und Thunderbolt-Sicherheit. Config: IOMMU streng (`my.dmaProtection`) |
| [Kaltstart](#kaltstart-angriff-cold-boot) | kurz nach dem Ausschalten | RAM-Verschlüsselung, LUKS-Schlüssel beim Ausschalten löschen |

## DMA-Angriff über Thunderbolt / USB4

**Ablauf:** Der Rechner läuft und ist gesperrt. Jemand steckt ein präpariertes Gerät an einen
Thunderbolt- oder USB4-Anschluss (sieht aus wie eine normale USB-C-Buchse). Thunderbolt reicht
PCIe nach außen durch, und PCIe-Geräte dürfen per **DMA** (Direct Memory Access) direkt im
Arbeitsspeicher lesen und schreiben, an CPU und Betriebssystem vorbei. Mit fertigen Werkzeugen
(z. B. PCILeech) dauert das Sekunden bis wenige Minuten:

- **Lesen:** der LUKS-Schlüssel der Platte, die entsperrte KeePassXC-Datenbank, geöffnete
  VeraCrypt-Container, Browser-Sitzungen.
- **Schreiben:** die Passwortprüfung des Sperrbildschirms im Speicher ausschalten und den
  Rechner danach ganz normal bedienen.

Sperrbildschirm, Festplattenverschlüsselung und Secure Boot helfen dagegen nicht: Der Angriff
braucht kein Passwort und ändert nichts auf der Platte.

**Warum USBGuard und der USB-Wächter nicht reichen:** Beide sehen nur USB-Geräte
(`SUBSYSTEM=="usb"` in `modules/security/usb-lock-guard.nix`). Ein Thunderbolt-Gerät meldet sich als
PCIe-Gerät an. Ohne USB-Teil bemerkt der Wächter es gar nicht. Hat es einen (z. B. ein Dock),
löst er zwar die Notabschaltung aus, das Auslesen kann bis dahin aber schon laufen.

### Bin ich betroffen?

```sh
ls /sys/bus/thunderbolt/devices/                               # leer oder fehlt: kein Thunderbolt/USB4
cat /sys/bus/thunderbolt/devices/domain*/security              # Sicherheitsstufe, siehe Tabelle
cat /sys/bus/thunderbolt/devices/domain*/iommu_dma_protection  # 1 = Kernel-DMA-Schutz aktiv
sudo dmesg | grep -iE 'AMD-Vi|DMAR|IOMMU'                      # läuft die IOMMU?
```

| `security` | Bedeutung |
|---|---|
| `none` | Jedes Gerät bekommt sofort PCIe-Zugriff. **Gefährlich.** |
| `user`, `secure` | PCIe erst nach einer Freigabe. Diese Config gibt nichts frei (kein `bolt`), also nie |
| `dponly`, `usbonly` | Gar kein PCIe über Thunderbolt, nur Bildschirm bzw. USB |

Ohne Thunderbolt/USB4 gibt es diesen Weg nicht. PCIe-Steckplätze im Gehäuse lassen sich im
laufenden Betrieb praktisch nicht nutzen. Alte FireWire-Karten haben dasselbe Problem wie
Thunderbolt.

### Gegenmaßnahmen

Im BIOS:

1. **IOMMU** einschalten: bei AMD „IOMMU“ bzw. „AMD-Vi“, bei Intel „VT-d“. Falls vorhanden
   zusätzlich „Kernel DMA Protection“ bzw. „Pre-Boot DMA Protection“. Danach muss
   `iommu_dma_protection` (oben) `1` zeigen. Mit IOMMU sieht ein Gerät nur den Speicher, den der
   Kernel ihm zuteilt.
2. **Thunderbolt/USB4:** Nutzt du keine Thunderbolt-Geräte (Dock, externe Grafikkarte), die
   Stufe auf „USB only“ / „DisplayPort and USB“ / „No PCIe Tunneling“ stellen oder Thunderbolt
   ganz ausschalten. Sonst mindestens „User Authorization“ oder „Secure Connect“, nie
   „No Security“.
3. **BIOS-Passwort** ([README → Secure Boot](README.md#secure-boot), Schritt 5), damit niemand
   die Einstellungen zurückstellt.

In der Config (`modules/hardening/memory.nix`, Schalter `my.dmaProtection` in
`hosts/desktop/default.nix`): Kernel-Parameter, die die IOMMU streng nutzen. Sie wirken nur,
wenn die IOMMU im BIOS an ist (Schritt 1).

| Parameter | Wirkung | Standard |
|---|---|---|
| `intel_iommu=on` | Intel: IOMMU einschalten (AMD: an, sobald im BIOS aktiv) | an |
| `iommu=force` | IOMMU immer nutzen | an |
| `iommu.passthrough=0` | kein Gerät bekommt ungefilterten Zugriff | an |
| `iommu.strict=1` | Freigaben sofort zurücknehmen, nicht gesammelt später. Kostet bei sehr schnellen SSDs und Netzwerkkarten etwas Leistung | an |
| `efi=disable_early_pci_dma` | DMA auch während des Bootens sperren, bevor die IOMMU läuft | aus: `my.dmaProtection.earlyBoot = true;` |

`efi=disable_early_pci_dma` verhindert auf manchen Mainboards den Start. Dann im Bootmenü die
vorherige Generation wählen und den Schalter wieder ausschalten. Alles zusammen abschalten:
`my.dmaProtection.enable = false;`.

Prüfen: `cat /proc/cmdline` zeigt die Parameter, `sudo dmesg | grep -iE 'AMD-Vi|DMAR'` die
laufende IOMMU, `iommu_dma_protection` (oben) muss `1` sein.

Der USB-Wächter könnte zusätzlich auf Thunderbolt-Geräte reagieren. Das ist noch nicht
umgesetzt: Beim Aufwachen aus der Bereitschaft melden sich Thunderbolt-Geräte anders neu an als
USB-Geräte und bräuchten eine eigene Ausnahme.

**Was bleibt:** Auch eine IOMMU ist kein vollständiger Schutz. Forscher haben gezeigt, dass
Geräte, die sich z. B. als Netzwerkkarte ausgeben, über Speicher, den sie legitim mit dem
Treiber teilen, trotzdem an Daten kommen („Thunderclap“, 2019). Am sichersten: kein PCIe über
Thunderbolt (Stufe `usbonly`/`dponly`) und den Rechner nicht lange gesperrt und unbeaufsichtigt
laufen lassen (automatisches Herunterfahren nach 60 min, README → Spuren & Notfall).

## Kaltstart-Angriff (Cold Boot)

**Ablauf:** RAM-Riegel verlieren ihren Inhalt nach dem Ausschalten nicht sofort, sondern über
Sekunden bis Minuten, mit Kältespray gekühlt noch deutlich länger. Wer den laufenden Rechner in
die Hände bekommt, zieht den Stecker, baut die Riegel aus und liest sie in einem anderen Rechner
aus. Oder er startet sofort neu von einem USB-Stick, der den Speicher kopiert. Gesucht wird vor
allem der **LUKS-Schlüssel**: Mit ihm lässt sich die Platte auch später ohne Passwort
entschlüsseln.

### Was die Config tut

In `modules/hardening/memory.nix` und `modules/hardening/luks-wipe.nix`:

| Schutz | Wirkung | Greift bei |
|---|---|---|
| `init_on_free=1` | Freigegebener Speicher wird sofort mit Nullen überschrieben. Beendete Programme hinterlassen nichts | Herunterfahren, Notabschaltung |
| LUKS-Schlüssel löschen | Zum Schluss wechselt systemd in ein kleines System im RAM (`/run/initramfs`), hängt von dort die Systempartition aus und schließt ihr LUKS-Gerät. Der Kernel überschreibt dabei den Schlüssel. Klappt das Aushängen nicht, löscht `cryptsetup luksSuspend` den Schlüssel trotzdem | Herunterfahren, Notabschaltung |
| RAM-Verschlüsselung (AMD SME) | Der Speicher-Controller verschlüsselt den ganzen RAM mit einem Schlüssel, der bei jedem Start neu entsteht und die CPU nie verlässt. Ausgelesene Riegel enthalten nur unlesbare Daten | **immer**, auch wenn jemand einfach den Strom abschaltet |

Wird der Strom einfach abgeschaltet, läuft kein Herunterfahren mehr, das etwas löschen könnte.
Dann schützt nur noch die RAM-Verschlüsselung. Sie muss im BIOS eingeschaltet werden.

**Swap** liegt nur im RAM (zram, `modules/hardening/traces.nix`), auf der Platte gibt es keinen. Mit
RAM-Verschlüsselung ist er verschlüsselt wie der restliche Speicher und beim Ausschalten weg.

### RAM-Verschlüsselung einrichten

Die Config setzt den Kernel-Parameter `mem_encrypt=on`. Wirken kann er nur, wenn die CPU es
kann und es im BIOS eingeschaltet ist:

1. **AMD** (Ryzen ab der ersten Generation, Threadripper, EPYC): im BIOS „SMEE“ bzw.
   „Secure Memory Encryption“ einschalten, meist unter *AMD CBS → CPU Common Options*. Manche
   Boards und Ryzen PRO bieten stattdessen „TSME“ (Transparent SME). Das braucht keinen
   Kernel-Parameter und funktioniert genauso.
   **Intel:** „Total Memory Encryption“ (TME) im BIOS, falls vorhanden (meist nur bei
   vPro-/Xeon-Modellen). Der Kernel-Parameter ist dort wirkungslos, schadet aber nicht.
2. Neu starten und prüfen:
   ```sh
   sudo dmesg | grep -i 'memory encryption'  # AMD: "Memory Encryption Features active: AMD SME"
   sudo dmesg | grep -i 'x86/tme'            # Intel: "x86/tme: enabled by BIOS"
   ```
   Bei TSME zeigt Linux nichts an. Dann zählt die BIOS-Einstellung.

**Probleme:**

- **Schwarzer Bildschirm nach dem Start:** Manche AMD-Grafik in der CPU (Raven Ridge, z. B.
  Ryzen 2000G/3000G) läuft nicht mit SME, auch mit dem NVIDIA-Treiber gab es Probleme. Im
  Bootmenü die vorherige Generation wählen, in `hosts/desktop/default.nix`
  `my.memoryEncryption.enable = false;` setzen und `rebuild`. TSME im BIOS geht dann oft
  trotzdem.
- Kostet wenige Prozent Leistung.

**Was es nicht schützt:** Angriffe auf den laufenden Rechner. DMA-Geräte (oben) bekommen den
Speicher vom Controller entschlüsselt geliefert, und wer auf dem laufenden System root ist,
sieht ohnehin alles.

### LUKS-Schlüssel beim Ausschalten prüfen

Nach dem Start muss es das kleine System für das Herunterfahren schon geben:

```sh
ls -l /run/initramfs/shutdown     # muss existieren
```

NixOS baut es sonst erst beim normalen Herunterfahren. Die Notabschaltung überspringt diesen
Schritt, deshalb baut die Config es schon beim Booten (kostet einige zig MB RAM). Fehlt die
Datei: `systemctl status generate-shutdown-ramfs`.

Beim Herunterfahren zeigt systemd kurz an, dass es in dieses System wechselt und die Geräte
schließt. Bleibt dabei ein LUKS-Gerät offen, meldet `luks-wipe: Schlüssel von … gelöscht`, dass
die Rückfallebene gegriffen hat.

### Im BIOS zusätzlich

- **Nicht von USB oder externen Laufwerken starten**, nur von der Systemplatte, und das mit dem
  BIOS-Passwort sichern. Sonst kann jemand direkt nach dem Ausschalten ein Programm starten, das
  den Speicher kopiert. Weil Secure Boot auch die Microsoft-Schlüssel enthält
  ([README → Secure Boot](README.md#secure-boot)), startet jedes von Microsoft signierte System,
  auch ein solches Werkzeug. Mit RAM-Verschlüsselung findet es allerdings nichts Lesbares mehr,
  denn beim Neustart entsteht ein neuer Schlüssel.
