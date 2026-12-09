# Grafiktreiber – gesteuert über `my.gpu` in hosts/desktop/default.nix
# In einer VM (my.vmGuest) gibt es die echte Grafikkarte nicht; dann nur der Treiber der
# VM (modules/system/vm-guest.nix).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  gpu = if config.my.vmGuest == "none" then config.my.gpu else "vm";
in
{
  options.my.gpu = lib.mkOption {
    type = lib.types.enum [
      "amd"
      "nvidia"
      "intel"
    ];
    description = "Hersteller der Grafikkarte (steuert Treiber und Umgebungsvariablen).";
  };

  config = lib.mkMerge [
    {
      # 32-Bit-Treiber nur mit Gaming (modules/programs/gaming.nix)
      hardware.graphics.enable = true;
    }

    (lib.mkIf (gpu == "amd") {
      hardware.amdgpu.initrd.enable = true;
    })

    (lib.mkIf (gpu == "intel") {
      hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
    })

    (lib.mkIf (gpu == "nvidia") {
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.nvidia = {
        modesetting.enable = true; # Pflicht für Wayland/Hyprland
        # true = Open-Kernel-Module (ab RTX 20xx / GTX 16xx). Ältere Karten: false.
        open = true;
        nvidiaSettings = true;
        powerManagement.enable = true;
        package = config.boot.kernelPackages.nvidiaPackages.stable;
      };
      environment.sessionVariables = {
        LIBVA_DRIVER_NAME = "nvidia";
        __GLX_VENDOR_LIBRARY_NAME = "nvidia";
        NVD_BACKEND = "direct";
      };
    })
  ];
}
