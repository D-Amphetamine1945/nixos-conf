# LUKS-Schlüssel beim Ausschalten löschen
#
# Solange die Systempartition eingehängt ist, kann der Kernel ihr LUKS-Gerät nicht
# schließen, und der Schlüssel bliebe bis zum Stromverlust im RAM. Deshalb wechselt
# systemd ganz am Ende des Herunterfahrens in ein kleines System im RAM
# (/run/initramfs), hängt von dort die Platte aus und schließt das LUKS-Gerät. Der
# Kernel überschreibt dabei den Schlüssel. Danach luksWipe (unten) als Rückfallebene.
# NixOS baut dieses RAM-System sonst erst beim normalen Herunterfahren – die
# Notabschaltung (../security/emergency.nix, poweroff-force) überspringt diesen Schritt.
# Deshalb schon beim Booten bauen; kostet einige zig MB RAM. Prüfen: ls /run/initramfs/shutdown
# Hintergrund (Kaltstart): README-Security.md
{ pkgs, ... }:
let
  # Läuft als letzter Schritt im RAM-System (/run/initramfs), kurz vor dem Ausschalten.
  # Normalerweise ist die Systempartition dann schon ausgehängt und ihr LUKS-Gerät
  # geschlossen, und das Skript findet nichts mehr. Ist ein LUKS-Gerät trotzdem noch offen
  # (Aushängen fehlgeschlagen), löscht luksSuspend seinen Schlüssel aus dem Kernel.
  luksWipe = pkgs.writeShellScript "luks-wipe" ''
    for dm in /sys/block/dm-*/dm; do
      [ -r "$dm/uuid" ] || continue
      read -r uuid < "$dm/uuid"
      case "$uuid" in
        CRYPT-LUKS*)
          read -r name < "$dm/name"
          if ${pkgs.cryptsetup}/bin/cryptsetup --disable-locks luksSuspend "$name"; then
            echo "luks-wipe: Schlüssel von $name gelöscht" > /dev/kmsg 2>/dev/null
          fi
          ;;
      esac
    done
    exit 0
  '';
in
{
  systemd.shutdownRamfs = {
    enable = true;
    contents."/etc/systemd/system-shutdown/luks-wipe".source = luksWipe;
    storePaths = [ "${pkgs.cryptsetup}/bin/cryptsetup" ];
  };
  systemd.services.generate-shutdown-ramfs.wantedBy = [ "multi-user.target" ];
}
