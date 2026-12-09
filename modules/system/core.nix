# Basis: Nix, Sprache, Benutzer, sudo, Firmware, zram
# (Bootloader: boot/loader.nix, Kommandozeilen-Tools: tools/cli.nix)
{
  lib,
  pkgs,
  username,
  palette,
  ...
}:
let
  c = palette;

  # ── Farben fürs Terminal (ANSI, 24 Bit) aus der Palette ─────────────
  esc = builtins.fromJSON ''"\u001b"'';
  nf = code: builtins.fromJSON ''"\u${code}"'';
  rgb =
    hex:
    lib.concatMapStringsSep ";" (
      i: toString (builtins.fromTOML "v = 0x${builtins.substring i 2 hex}").v
    ) [ 0 2 4 ];
  fg = hex: "${esc}[38;2;${rgb hex}m";
  bg = hex: "${esc}[48;2;${rgb hex}m";
  bold = "${esc}[1m";
  reset = "${esc}[0m";

  # sudo-Abfrage im Stil des Starship-Prompts (home/terminal.nix): ein Block mit schrägen
  # Kanten, dahinter die Frage. %p = Benutzer, dessen Passwort sudo will.
  sudoPrompt = lib.concatStrings [
    (fg c.accent)
    (nf "e0ba")
    (bg c.accent)
    (fg c.background)
    bold
    " ${nf "f023"} sudo "
    reset
    (fg c.accent)
    (nf "e0bc")
    reset
    " "
    (fg c.muted)
    "Passwort für "
    (fg c.foreground)
    bold
    "%p"
    reset
    (fg c.accent)
    bold
    " ❯ "
    reset
  ];
  sudoBadpass = "${fg c.urgent}${nf "f00d"}  Falsches Passwort, nochmal${reset}";
  sudoAuthfail = "${fg c.urgent}${bold}${nf "f00d"}  %d falsche Passwörter, sudo abgebrochen${reset}";
in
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

  # ── sudo: Passwortabfrage in Rosé-Pine-Farben (oben) ────────────────
  # passprompt_override: immer diese Abfrage, auch wo PAM eine eigene mitbringt.
  # pwfeedback: ein Stern pro Zeichen, damit man sieht, dass die Eingabe ankommt. Wer zuschaut,
  # sieht dabei die Länge des Passworts (wie bei tuigreet und hyprlock). Ohne Sterne: Zeile löschen.
  # An der Text-Konsole fehlen die Symbole der Nerd Font, dort erscheinen Platzhalter.
  security.sudo.extraConfig = ''
    Defaults passprompt_override
    Defaults pwfeedback
    Defaults passprompt="${sudoPrompt}"
    Defaults badpass_message="${sudoBadpass}"
    Defaults authfail_message="${sudoAuthfail}"
  '';

  # ── Hardware & Firmware ─────────────────────────────────────────────
  hardware.enableRedistributableFirmware = true; # inkl. CPU-Microcode
  services.fwupd.enable = true; # Firmware-Updates: fwupdmgr update

  # zram: komprimierter Swap im Arbeitsspeicher (bis zu 50 % des RAMs). Wird vor dem
  # Swap auf der Platte genutzt: schneller, und ausgelagerte Daten bleiben im RAM.
  zramSwap.enable = true;
}
