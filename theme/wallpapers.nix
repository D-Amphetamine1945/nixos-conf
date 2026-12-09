# Hintergrundbilder aus https://github.com/rose-pine/wallpapers
# Beim Bauen heruntergeladen (fester Commit, Prüfsumme), liegen also nicht im Repo.
#
#   desktop  Ordner für hyprpaper; wechselt alle 30 min zufällig (home/hyprland/default.nix)
#   boot     Hintergrund der Passwortabfrage beim Booten (modules/boot/splash.nix)
#
# Bild hinzufügen: Pfad aus dem Repo unten eintragen, als Hash erst "" – beim `rebuild` nennt
# Nix den richtigen ("got: sha256-…"), den dann einsetzen.
{
  fetchurl,
  imagemagick,
  runCommand,
}:
let
  rev = "5231136a4c03c027bad61f9a9d775f23feb1e5d9"; # Stand 28.11.2026

  fetch =
    path: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/rose-pine/wallpapers/${rev}/${path}";
      inherit hash;
    };

  desktop = [
    (fetch "photography/kainoa-kanter/moon.jpg" "sha256-2IjX3M6toTdAxyK6bBnqlAp10yVgHjZYarV39kP+t0s=")
    (fetch "photography/kainoa-kanter/bay.jpg" "sha256-YLHsj9SKuJNwiYxCQ5zFDrdEfTSEH89ue95yBvQZ+MI=")
    (fetch "photography/kainoa-kanter/clouds.jpg" "sha256-UH/bPRwoH0zo1pjEV4VfptodYRztIAWLmoq4CxRknhA=")
    (fetch "photography/snowy-evergreen.jpg" "sha256-dWrJmPQ1VyML26mfahlb8/+m1zpltm3IIa9ZQoHUVJQ=")
    (fetch "photography/single-celled/through-the-branches.jpg" "sha256-egafBi3KBwegz4IWMvA9uEpkLXzExXtrjXZewFQm8wo=")
    (fetch "photography/single-celled/river-tree.jpg" "sha256-dHcBHhKDKsGUaSAsX+UFFz4VWpZH4ZVzu4HUeAw6YXw=")
    (fetch "photography/single-celled/river.jpg" "sha256-T2db3X5Ch4vM/hqHpby6DJuXRbe8NzWJ0poF9Y95n10=")
    (fetch "photography/ANVTM/ANVTM.jpg" "sha256-05EK/Lg5Af59biSnGfxTlpSmN9hDG5xMQbd8sDGKrWo=")
    (fetch "minecraft/stahlgrave-tower.webp" "sha256-A2X+tLxhqhgGU89GTIdcr4kMEkdCoDYw99+okM6otwM=")
    (fetch "minecraft/intaria-triple.webp" "sha256-9pGFbEUM0I8w3touwvPUikQYsH0KGOJW2a18AWn3jMc=")
    (fetch "minecraft/grand-hall.png" "sha256-vwS7Jf23BFMR5R0D/8jMBKlRF01NV6ee1wrW4Y66vOo=")
  ];
in
{
  # Auf höchstens 4K verkleinert (einige sind 12 MB groß): spart RAM und Ladezeit in hyprpaper
  desktop = runCommand "rose-pine-wallpapers" { nativeBuildInputs = [ imagemagick ]; } ''
    mkdir $out
    for f in ${toString desktop}; do
      name=$(basename "$f")
      magick "$f[0]" -resize '3840x2160^>' -quality 92 "$out/''${name#*-}"
    done
  '';

  boot = fetch "miscellaneous/cameras.png" "sha256-j2DHIDaZTro+2OOeaGVWyKSi2VRZbQkV8BzsKzlaRrc=";
}
