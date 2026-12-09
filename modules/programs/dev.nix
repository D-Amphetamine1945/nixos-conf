# Entwicklung (systemweit): Docker (rootless), nix-ld
# Toolchains (Rust, Node, Python …) liegen benutzerbezogen in home/dev.nix.
# Schalter: my.docker.enable (modules/features.nix). nix-ld ist immer an.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  docker = config.virtualisation.docker.rootless.package;
in
{
  config = lib.mkMerge [
    (lib.mkIf config.my.docker.enable {
      # ── Docker rootless: Engine + CLI (inkl. `docker compose` und `docker buildx`) ─
      # Der Daemon läuft als dein Benutzer (systemd --user), nicht als root. Damit gibt es
      # keine Gruppe "docker" mehr, die faktisch Root-Rechte bedeutet, und freigegebene
      # Ports gehen nicht mehr an der Firewall vorbei.
      # Einschränkung: Ports < 1024 lassen sich nicht direkt freigeben (z. B. 8080 statt 80).
      virtualisation.docker.rootless = {
        enable = true;
        setSocketVariable = true; # DOCKER_HOST zeigt auf $XDG_RUNTIME_DIR/docker.sock
      };

      # Ersatz für autoPrune (gibt es nur für den root-Daemon):
      # wöchentlich ungenutzte Container/Images/Netzwerke aufräumen
      systemd.user.services.docker-prune = {
        description = "Ungenutzte Docker-Daten aufräumen (rootless)";
        after = [ "docker.service" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${docker}/bin/docker --host unix://%t/docker.sock system prune --force";
        };
      };
      systemd.user.timers.docker-prune = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "weekly";
          Persistent = true;
        };
      };
    })

    {
      # ── nix-ld: vorkompilierte Linux-Binaries ausführen ────────────────
      # (pip-Wheels mit nativen Teilen, npm-Pakete mit Binaries, VS-Code-Erweiterungen …)
      # Auch das Python von uv läuft darüber (home/dev.nix).
      programs.nix-ld.enable = true;
      # Zusätzlich zu den Standard-Bibliotheken (libstdc++, zlib, openssl, curl …): Grafik
      # und Fenster für Pakete wie matplotlib, opencv, PyQt/PySide, pygame
      programs.nix-ld.libraries = with pkgs; [
        libglvnd # libGL
        glib
        fontconfig
        freetype
        libxkbcommon
        libx11
        libxext
        libxrender
      ];
    }
  ];
}
