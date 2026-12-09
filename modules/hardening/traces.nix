# Spuren vermeiden: Was auf der Platte landet, lässt sich später auslesen – auch gelöscht,
# solange es nicht überschrieben ist. Deshalb liegen Logs, Verläufe, Temp-Dateien und
# Swap nur im RAM. Übersicht: README → Spuren & Notfall
# (Benutzerseite – Vorschaubilder, "Zuletzt verwendet", KeePassXC …: home/traces.nix)
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # Verläufe von zsh, bash, less, Python und Node: nur im RAM, bis zum Herunterfahren.
  # Beim Herunterfahren sichert ../services/log-archive.nix sie verschlüsselt.
  historyDir = "/run/session-history";

  # Diese Verzeichnisse kommen in den RAM (tmpfs) – Pfad = Größenlimit
  ramDirs = {
    "/var/log" = "256M"; # Journal, USBGuard- und Mullvad-Log, wtmp …
    "/var/lib/lastlog" = "16M"; # Login-Zeiten (pam_lastlog2)
  };
  mountUnit = dir: "${lib.replaceStrings [ "/" ] [ "-" ] (lib.removePrefix "/" dir)}.mount";
in
{
  # ── Logs nur im RAM ─────────────────────────────────────────────────
  fileSystems =
    lib.mapAttrs (_: size: {
      device = "tmpfs";
      fsType = "tmpfs";
      options = [
        "mode=0755"
        "size=${size}"
        "nosuid"
        "nodev"
        "noexec"
      ];
    }) ramDirs
    // {
      # Keine Zugriffszeiten: Sonst steht an jeder Datei, wann sie zuletzt geöffnet wurde.
      "/".options = [ "noatime" ];
    };

  services.journald.settings.Journal = {
    Storage = "volatile"; # /run/log/journal statt /var/log/journal
    RuntimeMaxUse = "128M";
  };

  # Was vor dieser Einstellung schon auf der Platte lag, wäre sonst unsichtbar unter dem
  # tmpfs weiter vorhanden. Deshalb bei jedem Start vor dem Einhängen löschen.
  systemd.services.wipe-disk-logs = {
    description = "Alte Logs unter den RAM-Verzeichnissen von der Platte löschen";
    unitConfig = {
      DefaultDependencies = false;
      RequiresMountsFor = [ "/var" ];
    };
    wantedBy = map mountUnit (lib.attrNames ramDirs);
    before = map mountUnit (lib.attrNames ramDirs);
    path = [ pkgs.util-linux ];
    serviceConfig.Type = "oneshot";
    script = lib.concatMapStrings (dir: ''
      if [ -d ${dir} ] && ! mountpoint -q ${dir}; then
        find ${dir} -xdev -mindepth 1 -delete || true
      fi
    '') (lib.attrNames ramDirs);
  };

  # ── /tmp im RAM ─────────────────────────────────────────────────────
  boot.tmp.useTmpfs = true;
  # Nix baut sonst in /tmp – große Builds würden den RAM füllen
  systemd.services.nix-daemon.environment.TMPDIR = "/var/tmp";

  # ── Keine Coredumps ─────────────────────────────────────────────────
  # Ein Absturzabbild enthält den Arbeitsspeicher des Programms – bei KeePassXC die
  # Passwörter. (Nicht systemd.coredump.enable = false: Dann schreibt der Kernel die
  # Abbilder als Datei "core" ins aktuelle Verzeichnis.)
  systemd.coredump.settings.Coredump = {
    Storage = "none";
    ProcessSizeMax = "0";
  };
  systemd.settings.Manager.DefaultLimitCORE = "0";
  security.pam.loginLimits = [
    {
      domain = "*";
      type = "-";
      item = "core";
      value = "0";
    }
  ];
  boot.kernel.sysctl."fs.suid_dumpable" = 0;

  # ── Swap nur im RAM ─────────────────────────────────────────────────
  # zram (../system/core.nix) ist komprimierter Swap im Arbeitsspeicher, ohne Rückschreiben auf die
  # Platte. Swap auf der Platte ist hart abgeschaltet, auch wenn der Installer welchen
  # anlegt (README → Installation: "Kein Swap").
  swapDevices = lib.mkForce [ ];
  assertions = [
    {
      assertion = config.boot.initrd.secrets == { };
      message = ''
        boot.initrd.secrets ist gesetzt (meist ein Keyfile aus dem Installer, z. B. für
        verschlüsselten Swap). Solche Dateien landen UNVERSCHLÜSSELT auf der Boot-Partition –
        wer sie liest, kann die zugehörigen Partitionen entsperren. Die Zeilen aus
        hosts/desktop/hardware-configuration.nix entfernen (Swap übernimmt zram).
      '';
    }
    {
      assertion = config.zramSwap.writebackDevice == null;
      message = "zram darf nicht auf die Platte zurückschreiben (zramSwap.writebackDevice).";
    }
  ];

  # ── Verläufe nur im RAM ─────────────────────────────────────────────
  systemd.tmpfiles.rules = [
    "d ${historyDir} 0711 root root -"
    "d ${historyDir}/root 0700 root root -"
    "d ${historyDir}/${username} 0700 ${username} users -"
    # Alte Verläufe von root auf der Platte entfernen
    "r /root/.bash_history"
    "r /root/.python_history"
    "r /root/.lesshst"
    "r /root/.node_repl_history"
  ];
  environment.variables = {
    LESSHISTFILE = "${historyDir}/$USER/less_history";
    PYTHON_HISTORY = "${historyDir}/$USER/python_history"; # ab Python 3.13
    NODE_REPL_HISTORY = "${historyDir}/$USER/node_repl_history";
  };
  # bash (z. B. root über `sudo -i`); zsh: home/terminal.nix
  programs.bash.interactiveShellInit = ''
    HISTFILE="${historyDir}/$USER/bash_history"
  '';
}
