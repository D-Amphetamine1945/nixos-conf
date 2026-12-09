# Entwicklung: Rust, Node.js/TypeScript, Python, direnv
# Schalter: my.dev.enable (modules/features.nix). fastfetch: home/terminal.nix
{
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  uv = "${pkgs.uv}/bin/uv";

  # python, python3, pip, pip3: das Python von uv statt dem aus Nix. Es läuft über nix-ld
  # (modules/programs/dev.nix) wie auf jeder anderen Distribution; damit funktionieren auch
  # pip-Pakete mit kompilierten Teilen (numpy, pandas, torch …), die mit dem Python aus Nix
  # ihre Bibliotheken nicht finden. Beim ersten Aufruf lädt uv es herunter (~30 MB).
  # In einer aktivierten venv gelten deren python und pip (stehen im PATH davor).
  findPython = ''
    py=$(${uv} python find --system --no-project --managed-python 2>/dev/null) || {
      echo "Python wird eingerichtet (uv python install) …" >&2
      ${uv} python install >&2 &&
        py=$(${uv} python find --system --no-project --managed-python)
    } || exit 1
  '';
  pythonCmd =
    name: args:
    pkgs.writeShellScriptBin name ''
      ${findPython}
      exec "$py" ${args} "$@"
    '';
in
{
  config = lib.mkMerge [
    {
      programs.zsh.shellAliases.neofetch = "fastfetch"; # Nachfolger von neofetch
    }

    (lib.mkIf osConfig.my.dev.enable {
      home.packages = with pkgs; [
        # Rust
        cargo
        rustc
        clippy
        rustfmt
        rust-analyzer
        gcc # Linker für Cargo (und C-Abhängigkeiten)
        gnumake
        pkg-config

        # Node.js / TypeScript
        nodejs # aktuelle LTS inkl. npm
        typescript
        tsx # TypeScript direkt ausführen
        nodemon
        pnpm
        eslint
        prettier
        typescript-language-server

        # Python (python/pip siehe oben; venv, pip, pip install --user wie gewohnt)
        (pythonCmd "python" "")
        (pythonCmd "python3" "")
        (pythonCmd "pip" "-m pip")
        (pythonCmd "pip3" "-m pip")
        pkgs.uv # Projekte (uv init/add/run), venvs, Werkzeuge (uv tool = pipx); `uv` oben ist der Pfad
        ruff # Linter + Formatter
      ];

      # pipx-Befehle gehen an uv: pipx install/run/list/upgrade/uninstall
      programs.zsh.shellAliases.pipx = "uv tool";

      # `cargo install` und `npm install -g` landen im Home-Verzeichnis (der Nix-Store ist schreibgeschützt)
      home.sessionVariables = {
        NPM_CONFIG_PREFIX = "$HOME/.npm-global";
        # uv nimmt immer sein eigenes Python (läuft über nix-ld), auch für venvs und `uv tool`
        UV_MANAGED_PYTHON = "1";
      };
      # Ans ENDE des PATH, hinter die Systempfade (nicht über home.sessionPath, das setzt
      # davor): Diese Ordner kann jedes Programm unter deinem Benutzer beschreiben. Stünden
      # sie vorne, könnte Schadcode z. B. ein falsches ~/.local/bin/sudo ablegen und dein
      # Passwort abgreifen. Gibt es einen Befehl auch im System, gilt der aus dem System.
      #   ~/.local/bin: pip install --user, uv tool / pipx, python3.x von uv
      home.sessionVariablesExtra = ''
        export PATH="$PATH:$HOME/.cargo/bin:$HOME/.npm-global/bin:$HOME/.local/bin"
      '';

      # direnv + nix-direnv: Abhängigkeiten pro Projekt (z. B. openssl für Rust-Crates)
      # über eine flake.nix/shell.nix im Projektordner + `.envrc` mit "use flake"
      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
      };
    })
  ];
}
