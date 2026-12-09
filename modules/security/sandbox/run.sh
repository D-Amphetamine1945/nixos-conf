#!@runtimeShell@
# Startet @app@ in der Sandbox. Vorlage, Nix setzt die Platzhalter ein; Erklärung und
# Einstellungen: modules/security/sandbox.nix
set -euo pipefail
PATH=@coreutils@/bin

app=@app@
net=@network@ # internet: eigenes Netz über pasta, nur Internet; host: Netz des Rechners
uid=$(id -u)
gid=$(id -g)
run=${XDG_RUNTIME_DIR:-/run/user/$uid}
base=${XDG_DATA_HOME:-$HOME/.local/share}/sandbox/$app
home=$base/home # Home der App (bleibt erhalten)
sb=$run/sandbox/$app # Sockets und /tmp dieser Sitzung (im RAM)
mkdir -p "$home" "$sb/tmp"
chmod 700 "$base" "$sb"

# Feste Zufalls-ID pro App statt /etc/machine-id: Die echte ist in allen Apps gleich und
# würde sie miteinander verknüpfbar machen.
if [ ! -s "$base/machine-id" ]; then
  mid=$(od -An -tx1 -N16 /dev/urandom | tr -d ' \n')
  echo "$mid" >"$base/machine-id"
fi

# Nur der eigene Benutzer statt aller Konten aus /etc/passwd
printf '%s:x:%s:%s::%s:/bin/sh\n' "$(id -un)" "$uid" "$gid" "$HOME" >"$sb/passwd"
printf '%s:x:%s:\n' "$(id -gn)" "$gid" >"$sb/group"

sandbox=
fail() {
  # Die wartende Sandbox beenden (sie startet ohne "go" ohnehin nicht)
  if [ -n "$sandbox" ]; then kill -KILL "$sandbox" 2>/dev/null || true; fi
  echo "$app: $*" >&2
  @notify@ --app-name="$app" "$app startet nicht" "$*" 2>/dev/null || true
  exit 1
}

bus=$sb/bus-$$
wl=$sb/wayland-$$
ready=$sb/ready-$$
go=$sb/go-$$
trap 'rm -f "$bus" "$wl" "$ready" "$go"' EXIT

# ── D-Bus nur gefiltert (xdg-dbus-proxy) ────────────────────────────────────
# Der Proxy meldet sich mit einem Byte, sobald er lauscht, und beendet sich, wenn die
# Sandbox (und dieses Skript) zu ist.
exec {sync}< <(exec @dbusProxy@ --fd=1 "${DBUS_SESSION_BUS_ADDRESS:-unix:path=$run/bus}" "$bus" --filter @dbusRules@)
read -r -N 1 -u "$sync" _ || fail "D-Bus-Filter (xdg-dbus-proxy) startet nicht"

args=(
  --unshare-all # eigene Namespaces für alles (Netz: siehe unten)
  --die-with-parent
  --new-session # kein Zugriff auf das Terminal, aus dem gestartet wurde
  --clearenv
  --proc /proc # zeigt nur die Prozesse der Sandbox
  --dev /dev # nur null, zero, random, tty …
  --ro-bind /nix/store /nix/store
  --ro-bind /run/current-system /run/current-system
  --ro-bind-try /run/opengl-driver /run/opengl-driver
  --ro-bind-try /bin/sh /bin/sh
  --ro-bind-try /usr/bin/env /usr/bin/env
  --bind "$sb/tmp" /tmp # pro App, damit ein zweiter Start die laufende App findet
  --ro-bind "$sb/passwd" /etc/passwd
  --ro-bind "$sb/group" /etc/group
  --ro-bind "$base/machine-id" /etc/machine-id
  # Laufzeitordner: nur Wayland (über den Sicherheitskontext), D-Bus (gefiltert), Ton.
  # Nicht: ssh-agent, gpg-agent, Schlüsselbund, Hyprland-Steuerung, Docker, systemd.
  --perms 0700 --dir "$run"
  --bind "$wl" "$run/wayland-0"
  --bind "$bus" "$run/bus"
  --bind-try "$run/pipewire-0" "$run/pipewire-0"
  --bind-try "$run/pulse/native" "$run/pulse/native"
  --dev-bind-try /dev/dri /dev/dri # Grafikbeschleunigung
  --bind "$home" "$HOME"
  --chdir "$HOME"
)

# /etc: nur was Programme zum Laufen brauchen (Schriften, Zertifikate, DNS, Zeitzone …)
for f in static fonts ssl pki hosts nsswitch.conf host.conf protocols services \
  localtime zoneinfo xdg profiles pipewire pulse alsa asound.conf gtk-3.0 gtk-4.0; do
  args+=(--ro-bind-try "/etc/$f" "/etc/$f")
done

# Netz: eigenes über pasta (DNS über den Resolver des Rechners) oder das des Rechners
if [ "$net" = host ]; then
  args+=(--share-net --ro-bind /etc/resolv.conf /etc/resolv.conf)
else
  echo "nameserver 169.254.1.1" >"$sb/resolv.conf"
  args+=(--ro-bind "$sb/resolv.conf" /etc/resolv.conf)
fi

# /sys für die Grafikkarte; Hersteller und Modell des Rechners (DMI) bleiben verborgen
for d in /sys/dev /sys/devices /sys/bus /sys/class; do
  args+=(--ro-bind-try "$d" "$d")
done
if [ -d /sys/devices/virtual/dmi ]; then
  args+=(--tmpfs /sys/devices/virtual/dmi)
fi

# NVIDIA-Geräte und (falls erlaubt) die Webcam
for d in /dev/nvidia*; do
  if [ -e "$d" ]; then args+=(--dev-bind "$d" "$d"); fi
done
if [ "@camera@" = 1 ]; then
  for d in /dev/video* /dev/media*; do
    if [ -e "$d" ]; then args+=(--dev-bind "$d" "$d"); fi
  done
fi

# Freigegebene Ordner aus dem echten Home (lesen und schreiben)
for f in @folders@; do
  mkdir -p "$HOME/$f"
  args+=(--bind "$HOME/$f" "$HOME/$f")
done

# Aussehen (nur lesen): GTK/Qt-Theme, Icons, Schriften, Mauszeiger, Ordnernamen
for f in .config/gtk-3.0 .config/gtk-4.0 .config/fontconfig .config/qt5ct .config/qt6ct \
  .config/user-dirs.dirs .config/user-dirs.locale .icons .local/share/icons \
  .local/share/themes .local/share/fonts .nix-profile; do
  args+=(--ro-bind-try "$HOME/$f" "$HOME/$f")
done

# Umgebung: nur unbedenkliche Variablen übernehmen (keine Tokens, kein SSH_AUTH_SOCK,
# kein DISPLAY: ohne X11 kann die App keine anderen Fenster mitlesen)
for v in LANG LANGUAGE LC_ALL LC_ADDRESS LC_COLLATE LC_CTYPE LC_IDENTIFICATION \
  LC_MEASUREMENT LC_MESSAGES LC_MONETARY LC_NAME LC_NUMERIC LC_PAPER LC_TELEPHONE LC_TIME \
  LOCALE_ARCHIVE LOCALE_ARCHIVE_2_27 TZ TZDIR USER LOGNAME \
  XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_DATA_DIRS XDG_CONFIG_DIRS \
  XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME \
  SSL_CERT_FILE NIX_SSL_CERT_FILE XCURSOR_THEME XCURSOR_SIZE XCURSOR_PATH \
  GTK_THEME GTK_PATH GDK_PIXBUF_MODULE_FILE GDK_SCALE GDK_DPI_SCALE \
  QT_PLUGIN_PATH QML2_IMPORT_PATH QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE QT_SCALE_FACTOR \
  QT_AUTO_SCREEN_SCALE_FACTOR QT_WAYLAND_DISABLE_WINDOWDECORATION \
  LIBVA_DRIVER_NAME __GLX_VENDOR_LIBRARY_NAME __EGL_VENDOR_LIBRARY_FILENAMES NVD_BACKEND \
  GBM_BACKEND VK_ICD_FILENAMES VK_DRIVER_FILES DESKTOPINTEGRATION; do
  if [ -n "${!v-}" ]; then args+=(--setenv "$v" "${!v}"); fi
done
args+=(
  --setenv HOME "$HOME"
  --setenv PATH "@shims@/bin:/run/current-system/sw/bin"
  --setenv TMPDIR /tmp
  --setenv XDG_RUNTIME_DIR "$run"
  --setenv XDG_SESSION_TYPE wayland
  --setenv WAYLAND_DISPLAY wayland-0
  --setenv DBUS_SESSION_BUS_ADDRESS "unix:path=$run/bus"
  --setenv NIXOS_OZONE_WL 1
  --setenv ELECTRON_OZONE_PLATFORM_HINT wayland
  --setenv QT_QPA_PLATFORM wayland
  --setenv GDK_BACKEND wayland
  --setenv GTK_USE_PORTAL 1 # Dateiauswahl und Links über das Desktop-Portal
  --setenv BROWSER xdg-open # = Portal (Ersatz-xdg-open), der Browser startet draußen
  --setenv GSETTINGS_BACKEND memory # dconf ist über D-Bus nicht erreichbar
  --setenv NO_AT_BRIDGE 1 # Barrierefreiheits-Bus (liest alle Fenster) ist gesperrt
  @extraArgs@
)

# Wayland-Sicherheitskontext anlegen, dann die Sandbox starten. Fd 3 hält den D-Bus-Proxy
# am Leben, solange die Sandbox läuft.
start=(@wlSecurityContext@ "$wl" @appId@ -- @bwrap@ "${args[@]}" --sync-fd 3)

if [ "$net" = host ]; then
  "${start[@]}" -- @exe@ "$@" 3<&"$sync" {sync}<&-
  exit
fi

# Eigenes Netz: Erst einen leeren Netz-Namespace anlegen (unshare, mit eigenem User-
# Namespace, der dir gehört), dort die Sperre fürs lokale Netz setzen und pasta
# anschließen. Danach startet darin die Sandbox; die App selbst kann das Netz nicht
# umbauen (ihr User-Namespace liegt eine Ebene tiefer).
# Der Wartende im Namespace meldet sich über "ready" (Fd 4) und startet nur, wenn über
# "go" (Fd 5) ein x kommt. Endet dieses Skript vorher, startet die App nicht.
mkfifo -m 600 "$ready" "$go"
exec {x}<>"$ready" {w}>"$ready" {r}<"$ready" {x}<&-
exec {x}<>"$go" {g}>"$go" {h}<"$go" {x}<&-
rm -f "$ready" "$go"

warten='printf x >&4 && exec 4>&- && read -r -N 1 ok <&5 && [ "$ok" = x ] && exec 5<&- && exec "$@"'
@unshare@ --user --map-current-user --net -- @runtimeShell@ -c "$warten" sandbox \
  "${start[@]}" --share-net -- @exe@ "$@" \
  3<&"$sync" 4>&"$w" 5<&"$h" {sync}<&- {w}>&- {h}<&- {r}<&- {g}>&- &
sandbox=$!
exec {w}>&- {h}<&-
read -r -N 1 -u "$r" _ || fail "kein eigenes Netz möglich (unshare)"
exec {r}<&-

# Lokale Netze sperren (lan-block.nft), dann Internet über pasta: keine Ports nach außen
# oder innen, kein Zugriff auf localhost des Rechners. pasta läuft im Hintergrund weiter
# und endet mit der Sandbox.
@nsenter@ --target "$sandbox" --user --net --preserve-credentials --keep-caps \
  @nft@ -f @lanBlock@ || fail "Sperre fürs lokale Netz (nftables) fehlt"
@pasta@ --config-net --quiet --ipv4-only -t none -u none -T none -U none \
  --map-host-loopback none --map-guest-addr none --dns-forward 169.254.1.1 \
  "$sandbox" || fail "kein Netz für die Sandbox (pasta)"

printf x >&"$g"
exec {g}>&-
wait "$sandbox"
