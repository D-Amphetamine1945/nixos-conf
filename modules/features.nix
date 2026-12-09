# Optionale Programme: Schalter, die pro Rechner an oder aus sein können. Standard: an.
# Die Auswahl steht in hosts/desktop/features.nix. Sie schreibt `bash scripts/install.sh`,
# das jeden Schalter einzeln abfragt (README → Optionale Programme).
#
# Neuer Schalter: hier eintragen, im Modul mit lib.mkIf config.my.<name>.enable nutzen
# (in home/ über osConfig.my.<name>.enable) und in scripts/install.sh in die Liste
# `features` aufnehmen.
{ lib, ... }:
let
  feature = description: lib.mkEnableOption description // { default = true; };
in
{
  options.my = {
    gaming.enable = feature "Gaming: Steam, Proton-GE, GameMode, Gamescope, MangoHud, 32-Bit-Grafiktreiber (modules/programs/gaming.nix)";
    vms.enable = feature "VMs: QEMU/KVM, libvirt, virt-manager, Mullvad-Kill-Switch für VMs (modules/programs/vms.nix)";
    dev.enable = feature "Entwicklung: Rust, Node.js/TypeScript, Python, direnv (home/dev.nix)";
    docker.enable = feature "Docker rootless (modules/programs/dev.nix)";
    vscode.enable = feature "VS Code (home/vscode.nix)";
    claudeCode.enable = feature "Claude Code (modules/programs/apps.nix)";
    obs.enable = feature "OBS Studio (modules/programs/apps.nix)";
    signal.enable = feature "Signal (modules/programs/apps.nix)";
    element.enable = feature "Element (modules/programs/apps.nix, home/element.nix)";
    vesktop.enable = feature "Vesktop – Discord mit Vencord (modules/programs/apps.nix)";
    ayugram.enable = feature "AyuGram – Telegram (modules/programs/apps.nix)";
    mullvadBrowser.enable = feature "Mullvad Browser (modules/programs/apps.nix)";

    # Kein Programm-Schalter: die VM-Software, wenn dieser Rechner selbst eine VM ist.
    # scripts/install.sh erkennt sie und fragt nach. (my.vms oben = VMs auf diesem Rechner.)
    vmGuest = lib.mkOption {
      type = lib.types.enum [
        "none"
        "vmware"
        "virtualbox"
        "qemu"
        "hyperv"
      ];
      default = "none";
      description = "VM-Software, in der dieser Rechner läuft; \"none\" = echte Hardware (modules/system/vm-guest.nix)";
    };
  };
}
