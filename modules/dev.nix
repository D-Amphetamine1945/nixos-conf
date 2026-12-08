# Docker: Engine + CLI (inkl. `docker compose` und `docker buildx`)
{ username, ... }:
{
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true; # wöchentlich ungenutzte Container/Images aufräumen
  };

  # Achtung: Mitglieder der Gruppe "docker" haben faktisch Root-Rechte.
  # Alternative ohne Root: virtualisation.docker.rootless = { enable = true; setSocketVariable = true; };
  users.users.${username}.extraGroups = [ "docker" ];
}
