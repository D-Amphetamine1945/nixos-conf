#!/usr/bin/env bash
# Hardware-Config für diesen Rechner erzeugen – README → Installation, Schritt 3.
# scripts/install.sh ruft es beim ersten Lauf selbst auf.
#
# Ersetzt hosts/desktop/hardware-configuration.nix durch die Hardware-Erkennung des laufenden
# Systems (nixos-generate-config) und ergänzt, was der grafische Installer bei „System
# verschlüsseln“ nur in seine eigene /etc/nixos/configuration.nix schreibt:
#   - boot.initrd.luks.devices."luks-…" für jede LUKS-Schicht unter /. Ohne diese Zeile fragt
#     das System beim Booten nicht nach dem Passwort und startet nicht.
#   - boot.loader.efi.efiSysMountPoint, falls die EFI-Partition nicht unter /boot hängt.
#   - system.stateVersion in hosts/desktop/default.nix.
# Bewusst NICHT übernommen: Keyfiles (boot.initrd.secrets) und verschlüsselter Swap. Ein
# Keyfile läge unverschlüsselt auf der Boot-Partition (siehe modules/hardening/traces.nix).
#
# Im installierten System als normaler Benutzer ausführen (fragt selbst nach sudo).
# Mehrfach ausführen schadet nicht.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
hw="$repo/hosts/desktop/hardware-configuration.nix"
host="$repo/hosts/desktop/default.nix"
installer=/etc/nixos/configuration.nix

die() {
  echo "Fehler: $*" >&2
  exit 1
}
note() { echo "  $*"; }

[ "$(id -u)" -ne 0 ] || die "Ohne sudo ausführen – das Skript fragt selbst, sonst gehören die Dateien root."
[ -d /sys/firmware/efi ] ||
  die "Der Rechner ist nicht per UEFI gestartet. Secure Boot und systemd-boot brauchen UEFI: im BIOS CSM/Legacy ausschalten und neu installieren."
command -v nixos-generate-config >/dev/null || die "nixos-generate-config fehlt – nur unter NixOS ausführen."
case "$(findmnt -nvo FSTYPE /)" in
  tmpfs | overlay | squashfs | iso9660) die "Das ist das Live-System. Erst installieren, neu starten, dann hier ausführen." ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "Hardware erkennen (nixos-generate-config) …"
sudo nixos-generate-config --show-hardware-config >"$work/hw.nix"
: >"$work/extra.nix"

# ── Verschlüsselung: jede LUKS-Schicht unter der Systempartition ──────────────────────
echo "Verschlüsselung:"
root=$(findmnt -nvo SOURCE /)
luks_parts=()
while read -r dev type; do
  [ "$type" = crypt ] || continue
  name=${dev##*/}
  # Partition unter der LUKS-Schicht (z. B. /dev/sda2) = einziger "slave" des dm-Geräts.
  # Nicht `lsblk -d -o PKNAME`: Mit -d löst lsblk keine Abhängigkeiten auf, PKNAME bleibt
  # bei dm-Geräten leer.
  slaves=(/sys/class/block/"$(lsblk -ndo KNAME "$dev")"/slaves/*)
  [ -e "${slaves[0]}" ] || die "Partition unter $dev nicht gefunden."
  part=/dev/${slaves[0]##*/}
  uuid=$(lsblk -ndo UUID "$part")
  [ -n "$uuid" ] || die "UUID der LUKS-Partition $part nicht gefunden."
  luks_parts+=("$part")
  if grep -qF "boot.initrd.luks.devices.\"$name\"" "$work/hw.nix"; then
    note "$name auf $part: von nixos-generate-config erkannt"
  else
    echo "  boot.initrd.luks.devices.\"$name\".device = \"/dev/disk/by-uuid/$uuid\";" >>"$work/extra.nix"
    note "$name auf $part: ergänzt"
  fi
done < <(lsblk -nrpso NAME,TYPE "$root")
[ "${#luks_parts[@]}" -gt 0 ] ||
  note "WARNUNG: Die Systempartition ist nicht verschlüsselt (kein LUKS). README → Installation: „System verschlüsseln“."

# Keyfile des Installers: Der Installer packt es in seine initrd, und die liegt
# unverschlüsselt auf der Boot-Partition. Öffnet es die Platte, kann das jeder, der die
# Boot-Partition kopiert – auch ohne dein Passwort.
for keyfile in /crypto_keyfile.bin /boot/crypto_keyfile.bin; do
  sudo test -f "$keyfile" || continue
  for part in "${luks_parts[@]}"; do
    if sudo cryptsetup open --test-passphrase --key-file "$keyfile" "$part" 2>/dev/null; then
      note "WARNUNG: $keyfile entsperrt $part, und eine Kopie davon liegt unverschlüsselt auf der"
      note "Boot-Partition. Nach dem ersten erfolgreichen Start mit dieser Config entfernen:"
      note "  sudo cryptsetup luksRemoveKey $part $keyfile && sudo shred -u $keyfile"
    fi
  done
done

# ── EFI-Partition ─────────────────────────────────────────────────────────────────────
esp=""
for m in /boot /boot/efi /efi; do
  if [ "$(findmnt -nro FSTYPE "$m" 2>/dev/null || true)" = vfat ]; then
    esp=$m
    break
  fi
done
[ -n "$esp" ] || die "Keine EFI-Partition (vfat) unter /boot, /boot/efi oder /efi gefunden."
echo "EFI-Partition: $esp"
if [ "$esp" != /boot ] && ! grep -q efiSysMountPoint "$work/hw.nix"; then
  echo "  boot.loader.efi.efiSysMountPoint = \"$esp\";" >>"$work/extra.nix"
  note "efiSysMountPoint ergänzt"
fi
size=$(df -Pm "$esp" | awk 'NR == 2 { print $2 }')
if [ "${size:-0}" -lt 500 ]; then
  note "WARNUNG: Die EFI-Partition ist nur $size MB groß. Secure Boot (lanzaboote) legt pro"
  note "Generation Kernel und initrd dort ab. Wird sie voll, schlägt der rebuild fehl; dann"
  note "alte Generationen löschen: nh clean all --keep 3"
fi

# ── hardware-configuration.nix schreiben ──────────────────────────────────────────────
if [ -s "$work/extra.nix" ]; then
  last=$(grep -n '^}' "$work/hw.nix" | tail -n 1 | cut -d: -f1)
  [ -n "$last" ] || die "Unerwartete Ausgabe von nixos-generate-config (keine schließende Klammer)."
  {
    head -n "$((last - 1))" "$work/hw.nix"
    echo
    echo "  # Ergänzt von scripts/hardware-config.sh (der Installer schreibt das nur in /etc/nixos/configuration.nix)"
    cat "$work/extra.nix"
    tail -n "+$last" "$work/hw.nix"
  } >"$hw"
else
  cat "$work/hw.nix" >"$hw"
fi
echo "Geschrieben: hosts/desktop/hardware-configuration.nix"

# ── system.stateVersion ───────────────────────────────────────────────────────────────
if [ -r "$installer" ]; then
  sv=$(sed -n 's/^[[:space:]]*system\.stateVersion[[:space:]]*=[[:space:]]*"\([0-9.]*\)".*/\1/p' "$installer" | head -n 1)
  if [ -n "$sv" ]; then
    sed -i "s/system\.stateVersion = \"[0-9.]*\";/system.stateVersion = \"$sv\";/" "$host"
    echo "system.stateVersion = \"$sv\" (aus $installer) → hosts/desktop/default.nix"
  else
    note "WARNUNG: system.stateVersion nicht in $installer gefunden – in hosts/desktop/default.nix von Hand eintragen."
  fi
  if grep -qE '^[^#]*(boot\.initrd\.secrets|keyFile)' "$installer"; then
    note "Hinweis: Keyfile-Zeilen aus $installer bewusst nicht übernommen."
  fi
else
  note "Hinweis: $installer fehlt – system.stateVersion in hosts/desktop/default.nix von Hand prüfen."
fi

# ── Swap auf der Platte ───────────────────────────────────────────────────────────────
disk_swap=$(swapon --noheadings --show=NAME 2>/dev/null | grep -v '^/dev/zram' || true)
if [ -n "$disk_swap" ]; then
  note "Hinweis: Swap auf der Platte aktiv ($(echo "$disk_swap" | tr '\n' ' ')). Nach dem rebuild"
  note "wird er nicht mehr benutzt, Swap läuft dann nur noch im RAM (zram, modules/hardening/traces.nix)."
fi

if [ -z "${INSTALL_SH:-}" ]; then # nicht von scripts/install.sh aufgerufen
  echo
  echo "Fertig. Weiter mit: bash scripts/install.sh (README → Installation, Schritt 3)."
fi
