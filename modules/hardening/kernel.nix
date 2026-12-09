# Kernel härten: weniger Angriffsfläche für Schadcode, der schon als dein Benutzer läuft
# (z. B. aus einer gekaperten App), um von dort an root oder den Kernel zu kommen.
# Alles hier ist für einen Desktop unauffällig: Docker (rootless), VMs, Steam, NVIDIA und die
# Sandbox (../security/sandbox.nix) laufen weiter. Bewusst nicht: der Kernel linux_hardened
# und das Abschalten von User-Namespaces (beides bräuchten Sandbox, Steam und Docker),
# lockKernelModules und lockdown (brechen NVIDIA, WLAN- und USB-Treiber).
{ ... }:
{
  boot.kernel.sysctl = {
    # ── Informationen über den Kernel verbergen ─────────────────────────
    # Kernel-Adressen (/proc/kallsyms …) und das Kernel-Log helfen beim Ausnutzen von
    # Kernel-Lücken. Lesen nur noch mit sudo: `sudo dmesg`. NixOS setzt sonst 1.
    "kernel.kptr_restrict" = 2;
    "kernel.dmesg_restrict" = 1;

    # ── BPF ─────────────────────────────────────────────────────────────
    # Eigene BPF-Programme in den Kernel laden war Einstieg für viele Kernel-Lücken. Nur noch
    # root (systemd, Docker); 1 lässt sich bis zum Neustart nicht zurückdrehen.
    "kernel.unprivileged_bpf_disabled" = 1;
    "net.core.bpf_jit_harden" = 2; # BPF-Code im Speicher schwerer als Sprungbrett nutzbar

    # ── io_uring ────────────────────────────────────────────────────────
    # Schnittstelle für schnelle asynchrone Ein-/Ausgabe. War 2022–2024 eine der häufigsten
    # Quellen für Root-Lücken; Google hat sie deshalb auf ChromeOS und den eigenen Servern
    # abgeschaltet und auf Android eingeschränkt. Auf dem Desktop braucht sie kaum etwas.
    # Meldet ein Programm deshalb einen Fehler (QEMU mit aio=io_uring, manche Datenbanken):
    # hier 0 setzen.
    "kernel.io_uring_disabled" = 2;

    # ── Terminal ────────────────────────────────────────────────────────
    # Ein Programm darf keine Tastatureingaben in dein Terminal schieben (TIOCSTI), die die
    # Shell nach seinem Ende ausführt.
    "dev.tty.legacy_tiocsti" = 0;
    # Exotische Terminal-Protokolle (Leitungsdisziplinen) nicht auf Zuruf nachladen
    "dev.tty.ldisc_autoload" = 0;

    # ── Dateien in /tmp ─────────────────────────────────────────────────
    # Keine Fallen über fremde Dateien und Pipes in /tmp (systemd setzt hier sonst 1)
    "fs.protected_fifos" = 2;
    "fs.protected_regular" = 2;

    # ── Speicher ────────────────────────────────────────────────────────
    # Mehr Zufall bei den Adressen von Programmen (ASLR, Höchstwerte für x86_64)
    "vm.mmap_rnd_bits" = 32;
    "vm.mmap_rnd_compat_bits" = 16;

    # ── Netzwerk ────────────────────────────────────────────────────────
    # ICMP-Redirects: Ein Gerät im selben Netz (offenes WLAN) könnte sonst Routen umbiegen,
    # z. B. am VPN vorbei. Der Rechner schickt selbst auch keine.
    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.secure_redirects" = 0;
    "net.ipv4.conf.default.secure_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    # Pakete mit vorgegebenem Weg (Source Routing) verwerfen
    "net.ipv4.conf.all.accept_source_route" = 0;
    "net.ipv4.conf.default.accept_source_route" = 0;
    "net.ipv6.conf.all.accept_source_route" = 0;
    "net.ipv6.conf.default.accept_source_route" = 0;
    # Schutz vor einem alten Trick, offene TCP-Verbindungen zu kapern (RFC 1337)
    "net.ipv4.tcp_rfc1337" = 1;
    # rp_filter bleibt, wie Mullvad es braucht (../vpn/mullvad.nix)
  };

  boot.kernelParams = [
    "slab_nomerge" # Kernel-Speicher verschiedener Art nicht mischen: Überläufe treffen weniger
    "page_alloc.shuffle=1" # Speicherseiten in zufälliger Reihenfolge vergeben
    "randomize_kstack_offset=on" # Kernel-Stack bei jedem Systemaufruf an anderer Stelle
    "vsyscall=none" # uralte feste Einsprungadresse weg (nur für Programme von vor ~2012)
    "debugfs=off" # Debug-Dateisystem mit vielen Kernel-Interna aus
  ];

  # ── Selten gebrauchte Kernel-Module ─────────────────────────────────
  # Ein Programm kann sonst Module nachladen lassen, nur indem es z. B. einen Socket mit
  # einem alten Netzprotokoll öffnet oder einen USB-Stick mit exotischem Dateisystem
  # einhängen lässt. Viele Kernel-Lücken der letzten Jahre steckten in genau diesem Code.
  # Braucht man eines davon doch: aus der Liste nehmen.
  boot.blacklistedKernelModules = [
    # Netzprotokolle (Amateurfunk, alte Netzwerke, Telefonie …)
    "dccp"
    "sctp"
    "rds"
    "tipc"
    "n-hdlc"
    "ax25"
    "netrom"
    "rose"
    "x25"
    "decnet"
    "econet"
    "af_802154"
    "ipx"
    "appletalk"
    "psnap"
    "p8022"
    "p8023"
    "can"
    "atm"
    # Dateisysteme (DVDs mit udf und squashfs/AppImages gehen weiter)
    "cramfs"
    "freevxfs"
    "jffs2"
    "hfs"
    "hfsplus"
    "jfs"
    "gfs2"
    "ocfs2"
    "nilfs2"
    "hpfs"
    "omfs"
    "qnx4"
    "qnx6"
    "sysv"
    "ufs"
    "befs"
    "adfs"
    "affs"
    "minix"
    "romfs"
    "ksmbd" # SMB-Server im Kernel
    # FireWire: Geräte dürfen per DMA in den Arbeitsspeicher (README-Security.md → DMA)
    "firewire-core"
    "firewire-ohci"
    "firewire-sbp2"
    # Test-Treiber für Videogeräte, schon mehrfach als Einstieg genutzt
    "vivid"
  ];
}
