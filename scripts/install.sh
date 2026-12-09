#!/usr/bin/env bash
# Installieren und optionale Programme an/aus: fragt pro Programm (Gaming, VMs …),
# ob es auf diesen Rechner soll, und ob der Rechner selbst eine VM ist (erkennt die
# VM-Software und schlägt sie vor). Baut dann das System mit nixos-rebuild.
#
#   bash scripts/install.sh                   fragen, bauen, umschalten
#   bash scripts/install.sh -y                nicht fragen, bisherige Auswahl behalten
#   bash scripts/install.sh boot              erst beim nächsten Start umschalten
#                                             (auch: switch, test, build, dry-build)
#   bash scripts/install.sh -- --show-trace   alles nach -- geht an nixos-rebuild
#
# Beim ersten Lauf (README → Installation, Schritt 3) erzeugt es vorher die Hardware-Config
# (scripts/hardware-config.sh). Neue Dateien meldet es bei Git an, sonst sieht Nix sie nicht.
# Die Auswahl steht in hosts/desktop/features.nix, die Schalter in modules/features.nix.
# Als normaler Benutzer ausführen, das Skript fragt selbst nach sudo.
set -euo pipefail

self=$(realpath "$0")
repo=$(cd "$(dirname "$self")/.." && pwd)
features_file="$repo/hosts/desktop/features.nix"
hw="$repo/hosts/desktop/hardware-configuration.nix"

# Optionale Programme: Schalter (my.<id>.enable) | Name | Inhalt | Größe (grob geschätzt,
# entpackt; teilen sich Programme Bibliotheken, spart Abschalten etwas weniger).
# Neuer Eintrag: auch in modules/features.nix.
features=(
  "gaming|Gaming|Steam, Proton-GE, GameMode, Gamescope, MangoHud, 32-Bit-Grafiktreiber|mehrere GB"
  "vms|VMs|QEMU/KVM, libvirt, virt-manager, Mullvad-Kill-Switch für VMs|ca. 1 GB"
  "dev|Entwicklung|Rust, Node.js/TypeScript, Python (uv, ruff), direnv|ca. 1–2 GB"
  "docker|Docker|rootless, mit compose und buildx|ca. 0,3 GB"
  "vscode|VS Code|Editor mit Gogh-Farben|ca. 0,5 GB"
  "claudeCode|Claude Code|KI-Assistent im Terminal|ca. 0,2 GB"
  "obs|OBS Studio|Bildschirmaufnahme und Streaming|ca. 0,5 GB"
  "signal|Signal|Messenger|ca. 0,4 GB"
  "element|Element|Matrix-Client|ca. 0,4 GB"
  "vesktop|Vesktop|Discord mit Vencord|ca. 0,3 GB"
  "ayugram|AyuGram|Telegram-Client|ca. 0,2 GB"
  "mullvadBrowser|Mullvad Browser|Browser gegen Fingerprinting|ca. 0,3 GB"
)

# Läuft der Rechner selbst in einer VM: Wert von my.vmGuest | Name (modules/system/vm-guest.nix)
vm_choices=(
  "none|keine VM (echte Hardware)"
  "vmware|VMware"
  "virtualbox|VirtualBox"
  "qemu|QEMU/KVM (virt-manager, SPICE)"
  "hyperv|Hyper-V"
)

die() {
  echo "Fehler: $*" >&2
  exit 1
}
note() { echo "  $*"; }

# Fragt ja/nein. $1 = Frage, $2 = Standard bei Enter (true/false). Ergebnis in $answer.
ask_yes_no() {
  local hint reply
  if [ "$2" = true ]; then hint="J/n"; else hint="j/N"; fi
  while true; do
    read -r -p "$1 [$hint] " reply || die "Keine Eingabe (Abbruch)."
    case "${reply,,}" in
      "") answer=$2 ;;
      j | ja | y | yes) answer=true ;;
      n | nein | no) answer=false ;;
      *)
        echo "  Bitte j oder n eingeben."
        continue
        ;;
    esac
    return
  done
}

# Bisheriger Wert eines Schalters aus features.nix, sonst true (= Standard in modules/features.nix)
current() {
  local v=""
  [ -f "$features_file" ] &&
    v=$(sed -n "s/^[[:space:]]*my\.$1\.enable[[:space:]]*=[[:space:]]*\(true\|false\);.*/\1/p" "$features_file" | head -n 1)
  echo "${v:-true}"
}

# Bisherige VM-Auswahl aus features.nix (leer, wenn noch keine)
current_vm() {
  [ -f "$features_file" ] || return 0
  sed -n 's/^[[:space:]]*my\.vmGuest[[:space:]]*=[[:space:]]*"\([a-z]*\)";.*/\1/p' "$features_file" | head -n 1
}

# Erkannte VM-Software als Wert von my.vmGuest
detected_vm() {
  case "$(systemd-detect-virt --vm 2>/dev/null || true)" in
    vmware) echo vmware ;;
    oracle) echo virtualbox ;;
    kvm | qemu) echo qemu ;;
    microsoft) echo hyperv ;;
    *) echo none ;;
  esac
}

vm_name() {
  local entry
  for entry in "${vm_choices[@]}"; do
    [ "${entry%%|*}" = "$1" ] && echo "${entry#*|}" && return
  done
  echo "$1"
}

# ── Argumente ─────────────────────────────────────────────────────────────────────────
args=("$@")
ask=1
action=switch
extra=()
while [ $# -gt 0 ]; do
  case "$1" in
    -y | --yes) ask=0 ;;
    switch | boot | test | build | dry-build) action=$1 ;;
    --)
      shift
      extra=("$@")
      break
      ;;
    -h | --help)
      sed -n '2,/^[^#]/{/^#/s/^# \{0,1\}//p;}' "$self"
      exit 0
      ;;
    *) die "Unbekanntes Argument: $1 (Hilfe: bash scripts/install.sh --help)" ;;
  esac
  shift
done

# ── Voraussetzungen ───────────────────────────────────────────────────────────────────
[ "$(id -u)" -ne 0 ] || die "Ohne sudo ausführen – das Skript fragt selbst, sonst gehören die Dateien root."
command -v nixos-rebuild >/dev/null || die "nixos-rebuild fehlt – nur unter NixOS ausführen."
[ "$ask" = 0 ] || [ -t 0 ] || die "Kein Terminal für Rückfragen. Mit -y wird die bisherige Auswahl übernommen."

# Frisch installiertes NixOS hat kein git: Skript in einer nix-shell mit git neu starten
if ! command -v git >/dev/null; then
  echo "git fehlt – starte neu in nix-shell -p git …"
  exec nix-shell -p git --run "$(printf '%q ' bash "$self" "${args[@]}")"
fi
git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1 ||
  die "$repo ist kein Git-Repo. Flakes brauchen eins: README → Installation, Schritt 2 (git clone)."

# Benutzer- und Rechnername aus flake.nix
flake_value() {
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$repo/flake.nix" | head -n 1
}
hostname=$(flake_value hostname)
username=$(flake_value username)
[ -n "$hostname" ] || die "hostname nicht in flake.nix gefunden."

# Die Config verwaltet die Benutzer selbst (users.mutableUsers = false, modules/security/secrets.nix).
# Heißt der Benutzer in flake.nix anders als der angemeldete, passt danach kein Login mehr.
if [ -n "$username" ] && [ "$username" != "$(id -un)" ]; then
  echo "WARNUNG: flake.nix legt den Benutzer \"$username\" an, angemeldet bist du als \"$(id -un)\"."
  note "Danach kannst du dich womöglich nicht mehr anmelden. Richtig wäre: username in flake.nix"
  note "anpassen (README → Vor der Installation anpassen)."
  if [ "$ask" = 1 ]; then ask_yes_no "Trotzdem weitermachen?" false; else answer=false; fi
  [ "$answer" = true ] || die "Abgebrochen."
fi

# ── Hardware-Config (nur beim ersten Lauf) ────────────────────────────────────────────
first_install=0
if grep -q PLATZHALTER "$hw"; then
  first_install=1
  echo "Erster Lauf: Hardware-Config erzeugen (scripts/hardware-config.sh)"
  echo
  INSTALL_SH=1 bash "$repo/scripts/hardware-config.sh"
  grep -q PLATZHALTER "$hw" && die "hosts/desktop/hardware-configuration.nix ist noch der Platzhalter."
  echo
fi

# ── Optionale Programme ───────────────────────────────────────────────────────────────
declare -A choice
if [ "$ask" = 1 ]; then
  echo "Optionale Programme – Enter übernimmt den Vorschlag (bisherige Auswahl)."
  echo "Größen grob geschätzt."
  for f in "${features[@]}"; do
    IFS='|' read -r id name desc size <<<"$f"
    echo
    echo "$name: $desc ($size)"
    ask_yes_no "  installieren?" "$(current "$id")"
    choice[$id]=$answer
  done
else
  for f in "${features[@]}"; do
    IFS='|' read -r id _ <<<"$f"
    choice[$id]=$(current "$id")
  done
fi

# ── VM ────────────────────────────────────────────────────────────────────────────────
# Vorschlag: was systemd-detect-virt erkennt, sonst die bisherige Auswahl
detected=$(detected_vm)
vm=$detected
[ "$vm" != none ] || vm=$(current_vm)
vm=${vm:-none}
if [ "$ask" = 1 ]; then
  echo
  echo "VM: Läuft dieser Rechner in einer virtuellen Maschine? Dann kommen die Gast-Werkzeuge"
  echo "dazu (Zwischenablage mit dem Host, Auflösung passend zum VM-Fenster)."
  echo "Erkannt: $(vm_name "$detected")"
  for i in "${!vm_choices[@]}"; do
    echo "  $i) ${vm_choices[$i]#*|}"
  done
  while true; do
    read -r -p "  Auswahl [Enter = $(vm_name "$vm")] " reply || die "Keine Eingabe (Abbruch)."
    [ -z "$reply" ] && break
    if [[ "$reply" =~ ^[0-9]+$ ]] && [ "$reply" -lt "${#vm_choices[@]}" ]; then
      vm=${vm_choices[$reply]%%|*}
      break
    fi
    echo "  Bitte eine Zahl von 0 bis $((${#vm_choices[@]} - 1)) eingeben."
  done
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
{
  echo "# Optionale Programme dieses Rechners – geschrieben von scripts/install.sh."
  echo "# Ändern: \`bash scripts/install.sh\` (fragt alles neu ab) oder hier true/false setzen und"
  echo "# \`rebuild\`. Was zu jedem Schalter gehört: modules/features.nix"
  echo "{"
  for f in "${features[@]}"; do
    IFS='|' read -r id name _ <<<"$f"
    echo "  my.$id.enable = ${choice[$id]}; # $name"
  done
  echo
  echo "  # VM-Software, wenn dieser Rechner eine VM ist (\"none\" = echte Hardware)"
  echo "  my.vmGuest = \"$vm\"; # $(vm_name "$vm")"
  echo "}"
} >"$tmp"

disabled=()
for f in "${features[@]}"; do
  IFS='|' read -r id name _ <<<"$f"
  [ "${choice[$id]}" = true ] || disabled+=("$name")
done
echo
if [ "${#disabled[@]}" -eq 0 ]; then
  echo "Auswahl: alle optionalen Programme"
else
  echo "Auswahl: alle optionalen Programme außer $(printf '%s, ' "${disabled[@]}" | sed 's/, $//')"
fi
[ "$vm" = none ] || echo "VM: $(vm_name "$vm") – Gast-Werkzeuge werden eingerichtet"

turned_off=0
if ! cmp -s "$tmp" "$features_file"; then
  for f in "${features[@]}"; do
    IFS='|' read -r id _ <<<"$f"
    if [ "$(current "$id")" = true ] && [ "${choice[$id]}" = false ]; then turned_off=1; fi
  done
  cat "$tmp" >"$features_file"
  note "gespeichert in hosts/desktop/features.nix"
fi

# ── Git: Flakes sehen nur Dateien, die Git kennt ──────────────────────────────────────
mapfile -d '' -t untracked < <(git -C "$repo" ls-files -z --others --exclude-standard)
if [ "${#untracked[@]}" -gt 0 ]; then
  echo
  echo "Diese Dateien kennt Git noch nicht, für Nix fehlen sie damit:"
  printf '  %s\n' "${untracked[@]}"
  if [ "$ask" = 1 ]; then ask_yes_no "Hinzufügen (git add)?" true; else answer=true; fi
  if [ "$answer" = true ]; then
    git -C "$repo" add -- "${untracked[@]}"
  else
    note "Nicht hinzugefügt – fehlt eine davon im Build, schlägt er fehl."
  fi
fi

# ── nixos-rebuild ─────────────────────────────────────────────────────────────────────
cmd=(nixos-rebuild "$action" --flake "$repo#$hostname" --option experimental-features "nix-command flakes" "${extra[@]}")
case "$action" in
  build | dry-build) ;; # bauen geht ohne root
  *) cmd=(sudo "${cmd[@]}") ;;
esac
echo
echo "→ ${cmd[*]}"
echo
if ! "${cmd[@]}"; then
  echo >&2
  echo "nixos-rebuild ist fehlgeschlagen. Die Auswahl bleibt gespeichert; nach einer Korrektur" >&2
  echo "ohne Rückfragen nochmal: bash scripts/install.sh -y" >&2
  exit 1
fi

# ── Danach ────────────────────────────────────────────────────────────────────────────
echo
case "$action" in
  switch | boot)
    if [ "$first_install" = 1 ]; then
      echo "Fertig. Jetzt neu starten (sudo reboot), danach README → Installation ab Schritt 5"
      note "(USBGuard-Regeln, Secure Boot)."
    else
      echo "Fertig."
    fi
    if [ "$turned_off" = 1 ]; then
      note "Abgeschaltete Programme belegen noch Platz, solange ältere Generationen sie enthalten"
      note "(die löscht nh nach 14 Tagen automatisch). Sofort freigeben, ohne Weg zurück zu"
      note "älteren Generationen: nh clean all --keep 1"
    fi
    ;;
  test) echo "Fertig. Gilt bis zum nächsten Neustart, danach startet wieder die bisherige Generation." ;;
  *) echo "Fertig." ;;
esac
