# Basis: Nix, Sprache, Benutzer, Firmware, zram
# (Bootloader: boot/loader.nix, Kommandozeilen-Tools: tools/cli.nix)
{
  pkgs,
  username,
  palette,
  ...
}:
{
  # ── Nix ─────────────────────────────────────────────────────────────
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    # Nur root: ein "trusted user" ist praktisch root (darf z. B. unsignierte Pfade in den
    # Store legen). Bauen geht auch ohne, `nh os switch` nutzt fürs Umschalten sudo.
    trusted-users = [ "root" ];
  };
  nixpkgs.config.allowUnfree = true; # Steam, VS Code, Claude Code, VeraCrypt …

  # nh: komfortableres nixos-rebuild + automatisches Aufräumen alter Generationen
  programs.nh = {
    enable = true;
    flake = "/home/${username}/nixos-conf";
    clean = {
      enable = true;
      extraArgs = "--keep-since 14d --keep 5";
    };
  };

  # ── Sprache, Zeit, Tastatur ─────────────────────────────────────────
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "de_DE.UTF-8";
  services.xserver.xkb.layout = "de";
  console = {
    useXkbConfig = true;
    # TTY und Login-Bildschirm (tuigreet) in Rosé-Pine-Farben; Index 0 = Hintergrund
    colors = [ palette.background ] ++ builtins.tail palette.ansi;
  };

  # ── Benutzer ────────────────────────────────────────────────────────
  users.users.${username} = {
    isNormalUser = true;
    description = username;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "audio"
    ];
    shell = pkgs.zsh;
  };
  programs.zsh.enable = true;
  environment.pathsToLink = [ "/share/zsh" ]; # Shell-Completions für System-Pakete

  # ── Hardware & Firmware ─────────────────────────────────────────────
  hardware.enableRedistributableFirmware = true; # inkl. CPU-Microcode
  services.fwupd.enable = true; # Firmware-Updates: fwupdmgr update

  # zram: komprimierter Swap im Arbeitsspeicher (bis zu 50 % des RAMs). Wird vor dem
  # Swap auf der Platte genutzt: schneller, und ausgelagerte Daten bleiben im RAM.
  zramSwap.enable = true;
}
