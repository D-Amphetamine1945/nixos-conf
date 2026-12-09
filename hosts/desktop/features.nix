# Optionale Programme dieses Rechners – geschrieben von scripts/install.sh.
# Ändern: `bash scripts/install.sh` (fragt alles neu ab) oder hier true/false setzen und
# `rebuild`. Was zu jedem Schalter gehört: modules/features.nix
{
  my.gaming.enable = true; # Gaming
  my.vms.enable = true; # VMs
  my.dev.enable = true; # Entwicklung
  my.docker.enable = true; # Docker
  my.vscode.enable = true; # VS Code
  my.claudeCode.enable = true; # Claude Code
  my.obs.enable = true; # OBS Studio
  my.signal.enable = true; # Signal
  my.element.enable = true; # Element
  my.vesktop.enable = true; # Vesktop
  my.ayugram.enable = true; # AyuGram
  my.mullvadBrowser.enable = true; # Mullvad Browser

  # VM-Software, wenn dieser Rechner eine VM ist ("none" = echte Hardware)
  my.vmGuest = "none"; # keine VM (echte Hardware)
}
