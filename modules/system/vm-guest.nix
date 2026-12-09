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

  # Fix für Hyprland mit vmwgfx (vm-guest/hyprland-vmwgfx.c), als kleine Bibliothek
  vmwgfxFix = pkgs.stdenv.mkDerivation {
    pname = "hyprland-vmwgfx-fix";
    version = "1";
    src = ./vm-guest/hyprland-vmwgfx.c;
    dontUnpack = true;
    strictDeps = true;
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.libdrm ];
    buildPhase = ''
      runHook preBuild
      $CC -O2 -Wall -Werror -shared -fPIC -o libhyprland-vmwgfx.so "$src" \
        $(pkg-config --cflags --libs libdrm)
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 libhyprland-vmwgfx.so $out/lib/libhyprland-vmwgfx.so
      runHook postInstall
    '';
  };

  # Hyprland aus nixpkgs, beim Start mit dem Fix geladen. start-hyprland (Sitzung im Login)
  # sucht Hyprland über PATH und findet so diesen Starter. Überschreibbar wie das Original,
  # das NixOS-Modul setzt darüber enableXWayland.
  hyprlandVmwgfx = lib.makeOverridable (
    {
      enableXWayland ? true,
    }:
    let
      hyprland = pkgs.hyprland.override { inherit enableXWayland; };
    in
    pkgs.symlinkJoin {
      name = "hyprland-vmwgfx-${hyprland.version}";
      inherit (hyprland) version passthru;
      meta = hyprland.meta // {
        outputsToInstall = [ "out" ]; # Handbuchseiten sind in paths schon dabei
      };
      paths = [ hyprland ] ++ lib.optional (hyprland ? man) hyprland.man;
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm $out/bin/Hyprland
        makeWrapper ${hyprland}/bin/Hyprland $out/bin/Hyprland \
          --prefix LD_PRELOAD : ${vmwgfxFix}/lib/libhyprland-vmwgfx.so
      '';
    }
  ) { };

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
    # wl_surface.attach" bzw. "Broken pipe". Ursache ist ein Fehler in Hyprland; der Fix in
    # vm-guest/hyprland-vmwgfx.c behebt ihn für alle Programme (Details dort).
    # Hyprland selbst bleibt unverändert aus dem Binary-Cache, nur dieser Fix wird gebaut
    # (wenige Sekunden). Echte Hardware bekommt nichts davon.
    (lib.mkIf (gpuDriver == "vmwgfx") {
      programs.hyprland.package = hyprlandVmwgfx;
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
