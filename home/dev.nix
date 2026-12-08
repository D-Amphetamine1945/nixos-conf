# Entwicklung: Rust, Node.js/TypeScript, direnv, fastfetch
{ pkgs, ... }:
{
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

    # System-Info (Nachfolger von neofetch)
    fastfetch
  ];

  programs.zsh.shellAliases.neofetch = "fastfetch";

  # `cargo install` und `npm install -g` landen im Home-Verzeichnis (der Nix-Store ist schreibgeschützt)
  home.sessionVariables.NPM_CONFIG_PREFIX = "$HOME/.npm-global";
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
}
