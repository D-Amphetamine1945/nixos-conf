# Virtualisierung: QEMU/KVM + libvirt + virt-manager
#
# Netzwerk-Schutz für VMs (virt-manager mit "QEMU/KVM", also qemu:///system):
#   1. Kill-Switch: VMs kommen nur durch den Mullvad-Tunnel ins Netz. Ist Mullvad
#      getrennt, haben sie gar kein Netz – deine echte IP kann nicht durchrutschen.
#      Auch Heimnetz und Router sind für VMs nicht erreichbar.
#   2. Netzwerkkarten, die am Host vorbei direkt ins LAN gehen (Bridge, Macvtap,
#      Usermode …), verhindern den Start der VM. Siehe README → VMs.
#   3. QEMU läuft nicht als root.
# Schalter: my.vms.enable (modules/features.nix)
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # WireGuard-Interface der Mullvad-App (prüfen bei verbundenem Mullvad: `ip link | grep mullvad`)
  mullvadIf = "wg0-mullvad";

  # Alle libvirt-Netze nutzen Bridges namens virbr0, virbr1, … (vom Hook unten erzwungen)
  killswitchRules = pkgs.writeText "vm-killswitch.nft" ''
    # Anlegen, löschen, neu anlegen: So ersetzt jeder Start die Regeln in einem Schritt.
    table inet vm_killswitch
    delete table inet vm_killswitch

    table inet vm_killswitch {
      chain forward {
        # Eigene Tabelle neben libvirt, Mullvad und NixOS-Firewall. Ein "drop" hier ist
        # endgültig, egal was die anderen Tabellen erlauben.
        type filter hook forward priority -10; policy accept;

        # Der Tunnel hat eine kleinere MTU als 1500: TCP-Segmentgröße anpassen,
        # sonst laden manche Seiten in der VM nicht.
        iifname "virbr*" oifname "${mullvadIf}" tcp flags syn tcp option maxseg size set rt mtu

        iifname "virbr*" oifname "${mullvadIf}" accept
        iifname "${mullvadIf}" oifname "virbr*" ct state established,related accept
        iifname "virbr*" oifname "virbr*" accept

        # Alles andere von und zu VMs verwerfen: Internet ohne Tunnel, Heimnetz, Router
        iifname "virbr*" counter drop
        oifname "virbr*" counter drop
      }
    }
  '';

  hookPath = "PATH=${
    lib.makeBinPath [
      pkgs.coreutils
      pkgs.gnugrep
    ]
  }";

  # libvirt ruft das beim Start jeder VM auf ($1 = Name, $2 = Vorgang, XML auf stdin).
  # Erlaubt sind nur Netzwerkkarten vom Typ "network" (libvirt-Netz über eine virbr-Bridge,
  # also durch den Kill-Switch). Bridge, Macvtap ("direct"), Usermode ("user") usw.
  # gehen am Kill-Switch vorbei.
  domainGuard = pkgs.writeShellScript "vm-net-guard-domain" ''
    ${hookPath}
    xml=$(cat)
    [ "$2" = prepare ] || exit 0
    bad=$(printf '%s\n' "$xml" \
      | grep -oE "<interface type=['\"][a-z]+" \
      | grep -oE "[a-z]+$" \
      | grep -vx network \
      | sort -u | tr '\n' ' ' || true)
    if [ -n "$bad" ]; then
      echo "VM '$1' blockiert: Netzwerkkarte vom Typ „''${bad% }“ umgeht den Mullvad-Kill-Switch." \
        "Nur libvirt-Netze (z. B. 'default', NAT) sind erlaubt – siehe README → VMs." >&2
      exit 1
    fi
  '';

  # Beim Start jedes libvirt-Netzes: keine Modi, die direkt ins LAN durchreichen, und
  # die Bridge muss virbr* heißen, sonst greift der Kill-Switch nicht.
  networkGuard = pkgs.writeShellScript "vm-net-guard-network" ''
    ${hookPath}
    xml=$(cat)
    [ "$2" = start ] || exit 0
    if printf '%s\n' "$xml" | grep -qE "<forward[^>]* mode=['\"](bridge|passthrough|private|vepa|hostdev)['\"]"; then
      echo "Netz '$1' blockiert: Dieser Modus reicht VMs direkt ins LAN durch (am Mullvad-Tunnel vorbei)." >&2
      exit 1
    fi
    br=$(printf '%s\n' "$xml" | grep -oE "<bridge name=['\"][^'\"]+" | grep -oE "[^'\"]+$" || true)
    case "$br" in
      "" | virbr*) ;;
      *)
        echo "Netz '$1' blockiert: Bridge '$br' muss mit 'virbr' beginnen, sonst greift der Kill-Switch nicht." >&2
        exit 1
        ;;
    esac
  '';
in
lib.mkIf config.my.vms.enable {
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      swtpm.enable = true; # TPM 2.0 (z. B. für Windows-11-VMs)
      # QEMU läuft als eigener Benutzer "qemu-libvirtd" statt als root: Bricht etwas
      # aus der VM aus, hat es keine Root-Rechte auf dem Host.
      runAsRoot = false;
    };
    hooks.qemu."10-net-guard" = domainGuard;
    hooks.network."10-net-guard" = networkGuard;
  };
  virtualisation.spiceUSBRedirection.enable = true; # USB-Geräte an VMs durchreichen
  programs.virt-manager.enable = true;

  # ── Kill-Switch ─────────────────────────────────────────────────────
  systemd.services.vm-killswitch = {
    description = "VMs nur über den Mullvad-Tunnel ins Netz lassen";
    wantedBy = [ "multi-user.target" ];
    before = [ "libvirtd.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.nftables}/bin/nft -f ${killswitchRules}";
      # Kein ExecStop: Die Regeln bleiben auch beim Neustart des Dienstes durchgehend aktiv.
    };
  };
  # libvirt startet nur, wenn der Kill-Switch steht. Schlägt er fehl, gibt es keine VMs
  # statt VMs ohne Schutz.
  systemd.services.libvirtd = {
    requires = [ "vm-killswitch.service" ];
    after = [ "vm-killswitch.service" ];
  };

  # Bewusst akzeptiert: Die Gruppe "libvirtd" ist faktisch root (VMs können
  # Host-Dateien/-Geräte einbinden). Ohne sie: virt-manager mit qemu:///session.
  users.users.${username}.extraGroups = [
    "libvirtd"
    "kvm"
  ];

  # qemu-system-* für alle Architekturen, qemu-img usw.
  # Achtung: Direkt per Kommandozeile gestartete QEMU-VMs laufen NICHT über libvirt und
  # damit nicht über den Kill-Switch (siehe README → VMs).
  environment.systemPackages = [ pkgs.qemu ];
}
