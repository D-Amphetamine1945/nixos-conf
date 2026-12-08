# Entwicklung (systemweit): Docker, nix-ld
# Toolchains (Rust, Node, Python …) liegen benutzerbezogen in home/dev.nix.
{ username, ... }:
{
  # ── Docker: Engine + CLI (inkl. `docker compose` und `docker buildx`) ─
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true; # wöchentlich ungenutzte Container/Images aufräumen
  };

  # Achtung: Mitglieder der Gruppe "docker" haben faktisch Root-Rechte.
  # Alternative ohne Root: virtualisation.docker.rootless = { enable = true; setSocketVariable = true; };
  users.users.${username}.extraGroups = [ "docker" ];

  # ── nix-ld: vorkompilierte Linux-Binaries ausführen ────────────────
  # (pip-Wheels mit nativen Teilen, npm-Pakete mit Binaries, VS-Code-Erweiterungen …)
  programs.nix-ld.enable = true;
}
