# shellcheck shell=bash
# Kontrollzentrum: liefert der Oberfläche (eww, home/kontrollzentrum/default.nix) den Zustand
# und führt aus, was dort geklickt wird. Vorlage: Nix setzt die @…@-Platzhalter ein.
#
#   kontrollzentrum                       öffnen bzw. schließen (Zahnrad, Super + A)
#   kontrollzentrum auf | zu
#   kontrollzentrum status                Zustand als JSON für eww
#   kontrollzentrum leiste                Zustand des Zahnrads als JSON für die Waybar
#   kontrollzentrum schalter NAME         kamera mikrofon vpn ruhe nachtlicht wach sperre
#   kontrollzentrum regler NAME WERT      laut mikro (0–100 %), waerme (0–100 = 6500–2500 K)
#   kontrollzentrum aktion NAME           ausschnitt ablage bildschirme ton netzwerk vpn-app
#                                         einstellungen sperren power stumm zurueck pause weiter

export PATH=@path@:$PATH

dir=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/kontrollzentrum # Zustand, nur im RAM
mkdir -p "$dir"
config=${XDG_CONFIG_HOME:-$HOME/.config}/kontrollzentrum # eww.yuck, eww.css

# Nachtlicht-Zeiten aus dem hyprsunset-Profil (home/hyprland/default.nix), als HHMM
nacht_von=@nachtVon@
nacht_bis=@nachtBis@
nacht_waerme=@nachtWaerme@ # Kelvin

eww() { command @eww@ --config "$config" "$@"; }

waybar_neu() {
  # Zahnrad sofort neu zeichnen (custom/kontrollzentrum: signal = 9)
  systemctl --user kill --signal=SIGRTMIN+9 --kill-whom=main waybar.service 2>/dev/null || true
}

offen() { [ -e "$dir/offen" ]; }

# ── Öffnen und schließen ──────────────────────────────────────────────────────
daemon_bereit() {
  eww ping >/dev/null 2>&1 && return 0
  systemctl --user start kontrollzentrum.service
  for _ in $(seq 30); do
    eww ping >/dev/null 2>&1 && return 0
    sleep 0.1
  done
  notify-send -a Kontrollzentrum "Kontrollzentrum startet nicht" \
    "Fehler: journalctl --user -u kontrollzentrum"
  return 1
}

auf() {
  daemon_bereit || return 1
  # Auf dem Bildschirm, auf dem gerade gearbeitet wird
  local mon screen=()
  mon=$(hyprctl monitors -j 2>/dev/null | jq -r 'first(.[] | select(.focused) | .name) // empty')
  [ -n "$mon" ] && screen=(--screen "$mon")
  touch "$dir/offen"
  eww update "kz=$(status)" kz-offen=true
  # Erst die unsichtbare Fläche, die einen Klick daneben auffängt, dann das Menü darüber
  eww open kontrollzentrum-schliessen "${screen[@]}"
  eww open kontrollzentrum "${screen[@]}"
  waybar_neu
}

zu() {
  rm -f "$dir/offen"
  if eww ping >/dev/null 2>&1; then
    eww update kz-offen=false
    eww close kontrollzentrum kontrollzentrum-schliessen >/dev/null 2>&1
  fi
  waybar_neu
}

# Nach einem Klick: Menü und Zahnrad gleich mit dem neuen Zustand zeichnen
neu() {
  offen && eww update "kz=$(status)"
  waybar_neu
}

# ── Zustand ───────────────────────────────────────────────────────────────────
# Kamera und Mikrofon (modules/security/camera-mic.nix); {} wenn ausgeschaltet
kamera_mikrofon() {
  local out=
  command -v camera-mic-status >/dev/null &&
    out=$(camera-mic-status 2>/dev/null | jq -c 'objects' 2>/dev/null)
  printf '%s\n' "${out:-"{}"}"
}

# Lautstärke von $1 (@DEFAULT_AUDIO_SINK@ / @DEFAULT_AUDIO_SOURCE@): "Prozent true|false"
lautstaerke() {
  # LC_ALL: "0.65" statt "0,65" (nur hier, gestartete Apps sollen deutsch bleiben)
  LC_ALL=C.UTF-8 wpctl get-volume "$1" 2>/dev/null |
    awk '{ printf "%d %s\n", $2 * 100 + 0.5, (/MUTED/ ? "true" : "false") }'
}

# Nachtlicht: hyprsunset folgt dem Zeitplan; ein Klick gilt bis zum nächsten Wechsel
# (Abend bzw. Morgen). Deshalb merkt sich die Datei, für welchen Abschnitt sie gilt.
abschnitt() {
  local jetzt
  jetzt=$((10#$(date +%H%M)))
  if ((jetzt >= nacht_von)); then
    echo "$(date +%F) nacht"
  elif ((jetzt < nacht_bis)); then
    echo "$(date -d yesterday +%F) nacht"
  else
    echo "$(date +%F) tag"
  fi
}

nachtlicht_an() {
  local jetzt gemerkt
  jetzt=$(abschnitt)
  gemerkt=$(cat "$dir/nachtlicht" 2>/dev/null) # z. B. "aus 2026-12-09 nacht"
  if [ "${gemerkt#* }" = "$jetzt" ]; then
    [ "${gemerkt%% *}" = an ]
  else
    [ "${jetzt##* }" = nacht ]
  fi
}

waerme() { # Kelvin
  local k
  k=$(cat "$dir/waerme" 2>/dev/null)
  case $k in '' | *[!0-9]*) k=$nacht_waerme ;; esac
  echo "$k"
}

nachtlicht() { # an | aus
  if [ "$1" = an ]; then
    hyprctl hyprsunset temperature "$(waerme)" >/dev/null
  else
    hyprctl hyprsunset identity >/dev/null
  fi
  echo "$1 $(abschnitt)" >"$dir/nachtlicht"
}

vpn_sperre_an() { mullvad lockdown-mode get 2>/dev/null | grep -qE '(^|[: ])on$'; }

wach_an() { systemctl --user is-active --quiet kontrollzentrum-wach.service; }

status() {
  local cammic=false cm vpn_status vpn vpn_info ort sperre=false ruhe=false wach=false
  local nacht=false k laut laut_stumm mikro mikro_stumm medien m_status m_kuenstler m_titel
  local host up laufzeit

  command -v camera-mic-status >/dev/null && cammic=true
  cm=$(kamera_mikrofon)

  vpn_status=$(mullvad status 2>/dev/null)
  case $vpn_status in
    Connected*)
      vpn=an
      # "Visible location: Sweden, Gothenburg. IPv4: …" → "Gothenburg"
      ort=$(printf '%s\n' "$vpn_status" | sed -n 's/.*Visible location: *\([^.]*\).*/\1/p' | head -n1)
      vpn_info=${ort#*, }
      vpn_info=${vpn_info:-verbunden}
      ;;
    Connecting*) vpn=wartet vpn_info="verbindet …" ;;
    Disconnect*) vpn=alarm vpn_info="getrennt" ;;
    "") vpn=alarm vpn_info="Dienst aus" ;;
    *) vpn=alarm vpn_info=${vpn_status%%$'\n'*} ;;
  esac
  vpn_sperre_an && sperre=true

  makoctl mode 2>/dev/null | grep -qx do-not-disturb && ruhe=true
  wach_an && wach=true
  nachtlicht_an && nacht=true
  k=$(waerme)

  read -r laut laut_stumm < <(lautstaerke @DEFAULT_AUDIO_SINK@)
  read -r mikro mikro_stumm < <(lautstaerke @DEFAULT_AUDIO_SOURCE@)

  # Laufende Wiedergabe (Browser, mpv, Spotify …), Felder getrennt durch \x1f
  medien=$(playerctl metadata --format $'{{status}}\x1f{{artist}}\x1f{{title}}' 2>/dev/null) || medien=
  IFS=$'\x1f' read -r m_status m_kuenstler m_titel <<<"$medien"

  read -r host </proc/sys/kernel/hostname
  read -r up _ </proc/uptime
  up=${up%.*}
  if ((up >= 86400)); then
    laufzeit="$((up / 86400)) d $((up % 86400 / 3600)) h"
  elif ((up >= 3600)); then
    laufzeit="$((up / 3600)) h $((up % 3600 / 60)) min"
  else
    laufzeit="$((up / 60)) min"
  fi

  jq -cn \
    --arg user "${USER:-$(id -un)}" --arg host "$host" --arg laufzeit "$laufzeit" \
    --argjson cammic "$cammic" --argjson cm "$cm" \
    --arg vpn "$vpn" --arg vpnInfo "$vpn_info" --argjson sperre "$sperre" \
    --argjson ruhe "$ruhe" --argjson wach "$wach" \
    --argjson nacht "$nacht" --argjson k "$k" \
    --argjson laut "${laut:-0}" --argjson lautStumm "${laut_stumm:-false}" \
    --argjson mikro "${mikro:-0}" --argjson mikroStumm "${mikro_stumm:-false}" \
    --arg mStatus "$m_status" --arg mKuenstler "$m_kuenstler" --arg mTitel "$m_titel" \
    '{
      user: $user, host: $host, laufzeit: $laufzeit,
      cammic: $cammic,
      kamera: (
        if ($cm.cameraUsers // "") != "" then {zustand: "live", info: "benutzt: \($cm.cameraUsers)"}
        elif $cm.camera == "on" then {zustand: "an", info: "freigegeben"}
        else {zustand: "aus", info: "gesperrt"} end),
      mikrofon: (
        if ($cm.microphoneUsers // "") != "" and $cm.microphone == "on"
          then {zustand: "live", info: "nimmt auf: \($cm.microphoneUsers)"}
        elif $cm.microphone == "on" then {zustand: "an", info: "an"}
        elif $cm.microphone == "muted" then {zustand: "aus", info: "stumm"}
        else {zustand: "aus", info: "stumm gehalten"} end),
      vpn: {zustand: $vpn, info: $vpnInfo},
      sperre: $sperre, ruhe: $ruhe, wach: $wach,
      nacht: $nacht, kelvin: $k,
      waerme: (((6500 - $k) / 40) | round | if . < 0 then 0 elif . > 100 then 100 else . end),
      laut: $laut, lautStumm: $lautStumm,
      mikro: $mikro, mikroStumm: ($mikroStumm or $cm.microphone == "off"),
      medien: {
        da: ($mStatus != ""), spielt: ($mStatus == "Playing"),
        titel: (if $mTitel == "" then "Unbekannter Titel" else $mTitel end),
        kuenstler: $mKuenstler
      }
    }'
}

# Zahnrad in der Waybar: Farbe und Tooltip
leiste() {
  local cm offen_=false wach=false
  cm=$(kamera_mikrofon)
  offen && offen_=true
  wach_an && wach=true
  jq -cn --argjson cm "$cm" --argjson offen "$offen_" --argjson wach "$wach" '{
    text: "",
    tooltip: (
      ["Kontrollzentrum (Super + A)"]
      + (if $cm.tooltip then ["", $cm.tooltip] else [] end)
      + (if $wach then ["", "Wach bleiben ist an: keine automatische Sperre"] else [] end)
      | join("\n")),
    class: [
      (if $cm.class == "live" then "live" else empty end),
      (if $wach then "wach" else empty end),
      (if $offen then "offen" else empty end)
    ]
  }'
}

# ── Schalter, Regler, Aktionen ────────────────────────────────────────────────
schalter() {
  case $1 in
    kamera)
      if [ "$(kamera_mikrofon | jq -r .camera)" = on ]; then
        kamera aus
      else
        zu # Die Passwortabfrage soll nicht unter dem Menü liegen
        kamera an
      fi
      ;;
    mikrofon)
      if [ "$(kamera_mikrofon | jq -r .microphone)" = on ]; then
        mikrofon aus
      else
        mikrofon an
      fi
      ;;
    vpn)
      case $(mullvad status 2>/dev/null | head -n1) in
        Connected* | Connecting*) mullvad disconnect ;;
        *) mullvad connect ;;
      esac
      ;;
    sperre)
      if vpn_sperre_an; then
        mullvad lockdown-mode set off
      else
        mullvad lockdown-mode set on
      fi
      ;;
    ruhe) makoctl mode -t do-not-disturb >/dev/null ;;
    wach)
      # Eine Idle-Sperre bei logind: hypridle sperrt nicht und fährt nicht herunter, solange
      # sie besteht. Endet mit dem Abmelden oder dem nächsten Klick.
      if wach_an; then
        systemctl --user stop kontrollzentrum-wach.service
      else
        systemd-run --user --quiet --collect --unit=kontrollzentrum-wach \
          --description="Kontrollzentrum: wach bleiben" \
          "$(command -v systemd-inhibit)" --what=idle --who=Kontrollzentrum \
          --why="Wach bleiben (Kontrollzentrum)" "$(command -v sleep)" infinity
      fi
      ;;
    nachtlicht)
      if nachtlicht_an; then
        nachtlicht aus
      else
        nachtlicht an
      fi
      ;;
  esac
  neu
}

regler() {
  local wert=${2%%.*}
  case $wert in '' | *[!0-9]*) return 2 ;; esac
  ((wert > 100)) && wert=100
  case $1 in
    laut) wpctl set-volume @DEFAULT_AUDIO_SINK@ "$wert%" ;;
    mikro) wpctl set-volume @DEFAULT_AUDIO_SOURCE@ "$wert%" ;;
    waerme)
      # 0 = 6500 K (neutral) … 100 = 2500 K (sehr warm), auf 100 K gerundet
      local k=$(((6500 - wert * 40 + 50) / 100 * 100))
      # eww meldet auch Werte, die es beim Zeichnen selbst setzt: nur echte Änderungen
      [ "$k" = "$(waerme)" ] && return 0
      echo "$k" >"$dir/waerme"
      nachtlicht an
      ;;
    *) return 2 ;;
  esac
}

aktion() {
  case $1 in
    ausschnitt)
      zu
      sleep 0.4 # Menü ausblenden lassen
      grim -g "$(slurp)" - | wl-copy && notify-send -a Screenshot "Screenshot" "Bereich kopiert"
      ;;
    ablage)
      wl-copy --clear
      wl-copy --primary --clear
      notify-send -a Kontrollzentrum "Zwischenablage geleert"
      ;;
    bildschirme) zu && nwg-displays && hyprctl reload ;;
    ton) zu && pwvucontrol ;;
    netzwerk) zu && nm-connection-editor ;;
    vpn-app) zu && mullvad-vpn ;;
    einstellungen) zu && einstellungen ;;
    sperren) zu && loginctl lock-session ;;
    power) zu && powermenu ;;
    stumm) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    mikro-stumm) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;; # ohne Kamera-/Mikrofon-Schalter
    zurueck) playerctl previous ;;
    pause) playerctl play-pause ;;
    weiter) playerctl next ;;
    *) return 2 ;;
  esac
  sleep 0.2 # Player und PipeWire brauchen einen Moment
  neu
}

case ${1:-umschalten} in
  umschalten) if offen; then zu; else auf; fi ;;
  auf) auf ;;
  zu) zu ;;
  status) status ;;
  leiste) leiste ;;
  regler) regler "${2:-}" "${3:-}" ;;
  schalter | aktion)
    # eww bricht Befehle nach 200 ms ab (Passwortabfrage, Apps): im Hintergrund weiter
    setsid -f "$0" "_$1" "${2:-}" >/dev/null 2>&1 </dev/null
    ;;
  _schalter) schalter "${2:-}" ;;
  _aktion) aktion "${2:-}" ;;
  *)
    echo "Benutzung: kontrollzentrum [auf|zu|status|leiste|schalter NAME|regler NAME WERT|aktion NAME]" >&2
    exit 2
    ;;
esac
