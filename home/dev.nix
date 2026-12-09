# Entwicklung: Rust, Node.js/TypeScript, Python, direnv, fastfetch
# Schalter: my.dev.enable (modules/features.nix). fastfetch ist immer da.
{
  lib,
  osConfig,
  pkgs,
  ...
}:
{
  config = lib.mkMerge [
    {
      # System-Info (Nachfolger von neofetch)
      home.packages = [ pkgs.fastfetch ];
      programs.zsh.shellAliases.neofetch = "fastfetch";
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

        # Python
        python3
        uv # Projekte, venvs, Pakete (statt pip)
        ruff # Linter + Formatter
      ];

      # `cargo install` und `npm install -g` landen im Home-Verzeichnis (der Nix-Store ist schreibgeschützt)
      home.sessionVariables = {
        NPM_CONFIG_PREFIX = "$HOME/.npm-global";
        # uv soll das Python aus Nix nutzen statt eigene (unter NixOS nicht lauffähige) Builds zu laden
        UV_PYTHON_DOWNLOADS = "never";
      };
      home.sessionPath = [
        "$HOME/.cargo/bin"
        "$HOME/.npm-global/bin"
      ];

      # direnv + nix-direnv: Abhängigkeiten pro Projekt (z. B. openssl für Rust-Crates)
      # über eine flake.nix/shell.nix im Projektordner + `.envrc` mit "use flake"
      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
      };
    })
  ];
}
