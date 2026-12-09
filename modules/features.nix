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
    gaming.enable = feature "Gaming: Steam, Proton-GE, GameMode, Gamescope, MangoHud, 32-Bit-Grafiktreiber (modules/gaming.nix)";
    notion.enable = feature "Notion als App-Fenster in eigenem ungoogled-chromium (modules/notion.nix)";
    vms.enable = feature "VMs: QEMU/KVM, libvirt, virt-manager, Mullvad-Kill-Switch für VMs (modules/virtualisation.nix)";
    dev.enable = feature "Entwicklung: Rust, Node.js/TypeScript, Python, direnv (home/dev.nix)";
    docker.enable = feature "Docker rootless (modules/dev.nix)";
    vscode.enable = feature "VS Code (home/vscode.nix)";
    claudeCode.enable = feature "Claude Code (modules/apps.nix)";
    obs.enable = feature "OBS Studio (modules/apps.nix)";
    signal.enable = feature "Signal (modules/apps.nix)";
    element.enable = feature "Element (modules/apps.nix, home/element.nix)";
    vesktop.enable = feature "Vesktop – Discord mit Vencord (modules/apps.nix)";
    ayugram.enable = feature "AyuGram – Telegram (modules/apps.nix)";
    mullvadBrowser.enable = feature "Mullvad Browser (modules/apps.nix)";
  };
}
