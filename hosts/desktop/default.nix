{ ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  # ANPASSEN: Grafikkarte – "amd", "nvidia" oder "intel"
  my.gpu = "amd";

  # Wert aus der bei der Installation generierten configuration.nix übernehmen
  # und danach NIE wieder ändern (steuert Datenformate, nicht die NixOS-Version).
  system.stateVersion = "26.11";
}
