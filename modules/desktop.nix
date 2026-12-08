# Desktop: Hyprland, Login, Audio, Schlüsselbund, Schriften
{
  config,
  lib,
  pkgs,
  ...
}:
{
  # ── Hyprland ────────────────────────────────────────────────────────
  # Die eigentliche Konfiguration (Lua) liegt in home/hyprland/.
  programs.hyprland.enable = true;

  # Electron/Chromium-Apps (Brave, Signal, VS Code …) nativ unter Wayland
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  xdg.portal = {
    enable = true;
    # Hyprland-Portal kommt automatisch; GTK-Portal für Dateidialoge & Dark Mode
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  };

  # ── Login: greetd + tuigreet ────────────────────────────────────────
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    settings.default_session = {
      user = "greeter";
      command = lib.concatStringsSep " " [
        (lib.getExe pkgs.tuigreet)
        "--time"
        "--asterisks"
        "--remember"
        "--remember-session"
        "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
      ];
    };
  };

  # ── Sperrbildschirm & Schlüsselbund ─────────────────────────────────
  security.pam.services.hyprlock = { };
  # Secret Service für Signal, Element, Brave – wird beim Login automatisch entsperrt
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;

  # ── Audio: PipeWire ─────────────────────────────────────────────────
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # ── Dateimanager-Integration (Papierkorb, USB-Sticks, Netzlaufwerke) ─
  services.gvfs.enable = true;
  services.udisks2.enable = true;

  programs.dconf.enable = true;

  # ── Schriften ───────────────────────────────────────────────────────
  fonts = {
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      nerd-fonts.jetbrains-mono
    ];
    fontconfig.defaultFonts = {
      sansSerif = [ "Noto Sans" ];
      serif = [ "Noto Serif" ];
      monospace = [ "JetBrainsMono Nerd Font" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}
