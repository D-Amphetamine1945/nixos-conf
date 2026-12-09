# Kommandozeilen-Tools (systemweit)
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    git
    curl
    wget
    ripgrep
    fd
    htop
    btop
    unzip
    p7zip
    pciutils
    usbutils
  ];
}
