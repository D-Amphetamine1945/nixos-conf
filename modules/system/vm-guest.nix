# Gast-Werkzeuge, wenn NixOS selbst in einer VM läuft: gemeinsame Zwischenablage mit dem Host
# und Bildschirmgröße passend zum VM-Fenster. Welche VM-Software: my.vmGuest in
# hosts/desktop/features.nix (scripts/install.sh erkennt sie und fragt nach).
#
# Unter Wayland klappt das nicht überall gleich gut:
#   VMware      Zwischenablage: vmware-user kann nur X11 und läuft deshalb über XWayland,
#               Hyprland gleicht sie mit Wayland ab. Auflösung: vmtoolsd über den Grafiktreiber.
#               Im Host: Ansicht → Automatisch anpassen → „Gast automatisch anpassen“.
#   VirtualBox  Guest Additions (VBoxClient). Im Host: Geräte → Gemeinsame Zwischenablage.
#   QEMU/KVM    spice-vdagent (Zwischenablage über XWayland), Auflösung über virtio-gpu.
#   Hyper-V     nur die Treiber. Eine gemeinsame Zwischenablage gibt es dort nur für X11-Desktops.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  vm = config.my.vmGuest;

  # Grafiktreiber der VM
  gpuDriver =
    {
      vmware = "vmwgfx";
      virtualbox = "vmwgfx"; # Grafikadapter VMSVGA (Standard)
      qemu = "virtio_gpu";
      hyperv = "hyperv_drm";
      none = null;
    }
    .${vm};

  # Dienst in der Hyprland-Sitzung für Gast-Werkzeuge, die nur X11 können. Ohne die
  # Variablen würde GTK Wayland nehmen, und die X11-Zwischenablage bliebe leer.
  x11SessionService = description: exec: {
    inherit description;
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    unitConfig.ConditionVirtualization = "vm"; # auf echter Hardware nie
    environment = {
      GDK_BACKEND = "x11";
      XDG_SESSION_TYPE = "x11";
    };
    serviceConfig = {
      ExecStart = exec;
      UnsetEnvironment = "WAYLAND_DISPLAY";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
in
{
  config = lib.mkMerge [
    # Grafiktreiber der VM schon im initrd: Sonst findet die Passwortabfrage beim Booten
    # (Plymouth) keinen Bildschirm und wartet bis zu 8 s, bevor sie erscheint.
    {
      boot.initrd.kernelModules = lib.optional (gpuDriver != null) gpuDriver;
    }

    # Mit vmwgfx wirft Hyprland jedes Programm raus, das auf der GPU zeichnet (Ghostty,
    # hyprpaper, Qt-Apps wie AyuGram, Electron, mpv …): "invalid arguments for
    # wl_surface.attach" bzw. "Broken pipe". Ursache ist ein Fehler in Hyprland, der Patch
    # behebt ihn für alle Programme. Details im Kopf der Patch-Datei.
    # Hyprland wird dafür in der VM selbst gebaut (nicht aus dem Cache): Der erste rebuild
    # dauert dann ein paar Minuten länger. Echte Hardware nimmt weiter das fertige Paket.
    (lib.mkIf (gpuDriver == "vmwgfx") {
      programs.hyprland.package = pkgs.hyprland.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./vm-guest/hyprland-vmwgfx.patch ];
      });
    })

    (lib.mkIf (vm == "vmware") {
      virtualisation.vmware.guest = {
        enable = true;
        # Standard ist "headless", sobald kein X-Server läuft (Hyprland ist keiner). Dann fehlt
        # vmware-user und damit die Zwischenablage.
        headless = false;
      };
      # NixOS startet vmware-user nur in X11-Sitzungen, hier also selbst
      systemd.user.services.vmware-user =
        x11SessionService "VMware: Zwischenablage mit dem Host (vmware-user)"
          "${config.security.wrapperDir}/vmware-user-suid-wrapper";

      # Drag & Drop mit dem Host braucht den Mount /run/vmblock-fuse. Das VMware-Modul hängt ihn
      # als Typ "fuse" ein, dafür sucht mount das Programm mount.fuse. Das gibt es seit
      # nixpkgs Oktober 2026 nicht mehr (fuse2 entfernt), der Mount scheitert dann beim
      # rebuild mit "wrong fs type". mount.fuse3 kann dasselbe; hier unter beiden Namen.
      # Entfernen, sobald https://github.com/NixOS/nixpkgs/pull/581265 in nixpkgs ist
      # (dann reicht fuse3 allein).
      system.fsPackages = [
        pkgs.fuse3
        (pkgs.runCommand "mount.fuse-via-fuse3" { } ''
          helper=${lib.getBin pkgs.fuse3}/bin/mount.fuse3
          test -x $helper
          mkdir -p $out/bin
          ln -s $helper $out/bin/mount.fuse
        '')
      ];
    })

    (lib.mkIf (vm == "virtualbox") {
      virtualisation.virtualbox.guest.enable = true;
    })

    (lib.mkIf (vm == "qemu") {
      services.qemuGuest.enable = true;
      services.spice-vdagentd.enable = true;
      systemd.user.services.spice-vdagent =
        x11SessionService "SPICE: Zwischenablage mit dem Host (spice-vdagent)"
          "${pkgs.spice-vdagent}/bin/spice-vdagent -x";
    })

    (lib.mkIf (vm == "hyperv") {
      virtualisation.hypervGuest.enable = true;
    })
  ];
}
