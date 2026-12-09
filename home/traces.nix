# Spuren vermeiden (Benutzerseite): Vorschaubilder, "Zuletzt verwendet", Verläufe und
# KeePassXC-Zustand landen nur im RAM oder gar nicht. Systemseite: modules/hardening/traces.nix
# Übersicht: README → Spuren & Notfall
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Diese Ordner werden durch einen Verweis in den RAM ersetzt ($XDG_RUNTIME_DIR =
  # /run/user/<id>, wird beim Abmelden geleert). Ordner im Home → Name im RAM.
  ramDirs = {
    ".cache/thumbnails" = "thumbnails"; # Vorschaubilder von Bildern, PDFs, Videos
    ".local/state/keepassxc" = "keepassxc"; # zuletzt geöffnete Datenbanken, Fenster
    ".local/share/org.gnome.TextEditor" = "gnome-text-editor"; # Entwürfe ungespeicherter Texte
    ".local/share/zoxide" = "zoxide"; # besuchte Ordner (`cd` mit zoxide, home/terminal.nix)
  };

  # Alte Dateien auf der Platte, die ab jetzt nicht mehr entstehen – bei jeder Anmeldung löschen
  leftovers = [
    ".zsh_history"
    ".bash_history"
    ".python_history"
    ".lesshst"
    ".local/state/lesshst"
    ".node_repl_history"
    ".local/share/recently-used.xbel"
    ".cache/keepassxc" # Speicherort älterer KeePassXC-Versionen
    ".local/share/zathura" # Verlauf, Lesezeichen, zuletzt gelesene Seite
  ];

  # KeePassXC: nichts über deine Datenbanken merken, schnell sperren
  keepassxc = {
    General = {
      RememberLastDatabases = "false";
      RememberLastKeyFiles = "false";
      OpenPreviousDatabasesOnStartup = "false";
    };
    Security = {
      LockDatabaseScreenLock = "true"; # sperren, sobald der Bildschirm gesperrt wird
      LockDatabaseIdle = "true";
      LockDatabaseIdleSeconds = "300"; # … und nach 5 min ohne Benutzung
      ClearClipboard = "true";
      ClearClipboardTimeout = "10"; # kopierte Passwörter nach 10 s aus der Zwischenablage
    };
  };
in
{
  # Angewendet bei jeder Anmeldung und bei jedem `rebuild` (systemd-tmpfiles --user).
  # Absichtlich nicht über systemd.user.tmpfiles von Home Manager: Das führt die Regeln auch
  # beim Booten aus, vor der Anmeldung – dann gibt es %t (/run/user/<id>) noch nicht.
  xdg.configFile."user-tmpfiles.d/traces.conf".text = lib.concatLines (
    lib.concatLists (
      lib.mapAttrsToList (home: ram: [
        "d %t/${ram} 0700 - - -"
        "L+ %h/${home} - - - - %t/${ram}" # ersetzt einen vorhandenen Ordner samt Inhalt
      ]) ramDirs
    )
    ++ map (path: "R %h/${path}") leftovers
  );

  # ── "Zuletzt verwendet" aus ─────────────────────────────────────────
  # GTK-Programme (Dateidialoge, PCManFM, GNOME Text Editor …) führen sonst eine Liste in
  # ~/.local/share/recently-used.xbel
  gtk.gtk3.extraConfig = {
    gtk-recent-files-enabled = false;
    gtk-recent-files-max-age = 0;
  };
  gtk.gtk4.extraConfig.gtk-recent-files-enabled = false;
  dconf.settings."org/gnome/desktop/privacy" = {
    remember-recent-files = false;
    recent-files-max-age = 0;
    remember-app-usage = false;
  };

  # ── KeePassXC ───────────────────────────────────────────────────────
  # Nicht über das Home-Manager-Modul: Das macht die Datei schreibgeschützt, und KeePassXC
  # könnte keine Einstellung mehr speichern. Stattdessen nur diese Werte bei jedem
  # `rebuild` setzen – alles andere bleibt in KeePassXC einstellbar.
  home.activation.keepassxcPrivacy = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    ''
      ini="${config.xdg.configHome}/keepassxc/keepassxc.ini"
      run mkdir -p "$(dirname "$ini")"
      run touch "$ini"
    ''
    + lib.concatStrings (
      lib.flatten (
        lib.mapAttrsToList (
          section:
          lib.mapAttrsToList (
            key: value: ''
              run ${pkgs.crudini}/bin/crudini --set "$ini" ${section} ${key} ${value}
            ''
          )
        ) keepassxc
      )
    )
  );
}
