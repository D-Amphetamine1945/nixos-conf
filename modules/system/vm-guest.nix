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
      boot.initrd.kernelModules =
        {
          vmware = [ "vmwgfx" ];
          virtualbox = [ "vmwgfx" ]; # Grafikadapter VMSVGA (Standard)
          qemu = [ "virtio_gpu" ];
          hyperv = [ "hyperv_drm" ];
          none = [ ];
        }
        .${vm};
    }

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
