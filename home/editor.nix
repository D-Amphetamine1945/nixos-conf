# Kleiner GUI-Texteditor: GNOME Text Editor in Rosé-Pine-Farben, auch als $EDITOR
# (git commit, sudoedit, crontab -e …)
{ pkgs, palette, ... }:
let
  c = palette;
  h = hex: "#${hex}";

  # $EDITOR: im Desktop das GUI-Fenster, ohne Desktop (TTY, SSH) nano.
  # --standalone = eigener Prozess, der wartet, bis das Fenster geschlossen ist
  # (sonst kehrt z. B. `git commit` sofort mit leerer Nachricht zurück).
  edit = pkgs.writeShellScriptBin "edit" ''
    if [ -n "$WAYLAND_DISPLAY" ]; then
      exec ${pkgs.gnome-text-editor}/bin/gnome-text-editor --standalone "$@"
    else
      exec ${pkgs.nano}/bin/nano "$@"
    fi
  '';
in
{
  home.packages = [
    pkgs.gnome-text-editor
    edit
  ];

  home.sessionVariables = {
    EDITOR = "edit";
    VISUAL = "edit";
    # Secrets (`secrets` bzw. `sops …`) im Terminal bearbeiten: GNOME Text Editor
    # speichert ungesicherte Änderungen automatisch als Entwurf in
    # ~/.local/share/org.gnome.TextEditor/drafts – bei entschlüsselten Secrets
    # wäre das eine Klartext-Kopie auf der Platte.
    SOPS_EDITOR = "nano";
  };

  dconf.settings."org/gnome/TextEditor" = {
    style-scheme = c.slug;
    restore-session = false; # mit leerem Fenster starten statt alter Sitzung
    use-system-font = false;
    custom-font = "JetBrainsMono Nerd Font 11";
    show-line-numbers = true;
    highlight-current-line = true;
    highlight-matching-brackets = true;
    spellcheck = false;
  };

  xdg.mimeApps.defaultApplications =
    builtins.listToAttrs (
      map
        (t: {
          name = t;
          value = "org.gnome.TextEditor.desktop";
        })
        [
          "text/plain"
          "text/markdown"
          "text/x-log"
          "application/json"
          "application/x-yaml"
          "application/toml"
          "application/x-shellscript"
        ]
    );

  # Farbschema für den Editor (GtkSourceView 5)
  # Syntaxfarben nach Rosé Pine: Schlüsselwörter pine, Funktionen rose, Typen foam,
  # Texte und Zahlen gold, Kommentare muted
  xdg.dataFile."gtksourceview-5/styles/${c.slug}.xml".text = ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!-- Generiert aus theme/${c.slug}.nix – Farben dort ändern -->
    <style-scheme id="${c.slug}" name="${c.name}" version="1.0">
      <author>nixos-conf</author>
      <description>${c.name}-Farbschema</description>
      <metadata>
        <property name="variant">dark</property>
      </metadata>

      <color name="bg"       value="${h c.background}"/>
      <color name="fg"       value="${h c.foreground}"/>
      <color name="cursor"   value="${h c.cursor}"/>
      <color name="surface"  value="${h c.surface}"/>
      <color name="overlay"  value="${h c.overlay}"/>
      <color name="muted"    value="${h c.muted}"/>
      <color name="comment"  value="${h c.dim}"/>
      <color name="red"      value="${h c.urgent}"/>
      <color name="green"    value="${h c.deep}"/>
      <color name="yellow"   value="${h c.warning}"/>
      <color name="blue"     value="${h c.success}"/>
      <color name="magenta"  value="${h c.accent}"/>
      <color name="cyan"     value="${h c.accentAlt}"/>

      <!-- Editor -->
      <style name="text"                foreground="fg"      background="bg"/>
      <style name="selection"           foreground="fg"      background="overlay"/>
      <style name="selection-unfocused" foreground="fg"      background="surface"/>
      <style name="cursor"              foreground="cursor"/>
      <style name="current-line"        background="surface"/>
      <style name="line-numbers"        foreground="muted"   background="bg"/>
      <style name="current-line-number" foreground="fg"      background="surface" bold="true"/>
      <style name="bracket-match"       foreground="bg"      background="cyan"    bold="true"/>
      <style name="bracket-mismatch"    foreground="fg"      background="red"/>
      <style name="search-match"        foreground="bg"      background="yellow"/>
      <style name="right-margin"        foreground="overlay" background="surface"/>
      <style name="draw-spaces"         foreground="overlay"/>
      <style name="background-pattern"  background="surface"/>

      <!-- Syntax -->
      <style name="def:comment"         foreground="comment" italic="true"/>
      <style name="def:shebang"         foreground="comment" bold="true"/>
      <style name="def:keyword"         foreground="green" bold="true"/>
      <style name="def:statement"       foreground="green"/>
      <style name="def:preprocessor"    foreground="magenta"/>
      <style name="def:type"            foreground="blue"/>
      <style name="def:function"        foreground="cyan"/>
      <style name="def:builtin"         foreground="red"/>
      <style name="def:special-char"    foreground="green"/>
      <style name="def:string"          foreground="yellow"/>
      <style name="def:constant"        foreground="yellow"/>
      <style name="def:number"          foreground="yellow"/>
      <style name="def:boolean"         foreground="cyan"/>
      <style name="def:error"           underline="error"    underline-color="red"/>
      <style name="def:warning"         underline="error"    underline-color="yellow"/>
      <style name="def:note"            foreground="bg"      background="yellow"  bold="true"/>
      <style name="def:net-address"     foreground="magenta" underline="single"/>
      <style name="def:heading"         foreground="magenta" bold="true"/>
      <style name="def:emphasis"        italic="true"/>
      <style name="def:strong-emphasis" bold="true"/>
      <style name="def:insertion"       foreground="blue"/>
      <style name="def:deletion"        foreground="red"/>
    </style-scheme>
  '';
}
