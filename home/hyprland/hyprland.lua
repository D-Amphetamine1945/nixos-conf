---------------------------------------------------------------------------
-- Hyprland-Konfiguration (Lua, Hyprland >= 0.55)
-- Doku:   https://wiki.hypr.land/configuring/
-- `theme`, `cursor`, `vm` und `trusted` setzt Nix oben ein (home/hyprland/default.nix).
---------------------------------------------------------------------------


---- PROGRAMME ----
local terminal    = "ghostty"
local terminal2   = "foot" -- Ersatz, falls Ghostty nicht startet
local fileManager = "pcmanfm"
local menu        = "fuzzel"
local browser     = "brave"


---- BERECHTIGUNGEN ----
-- Den Bildschirm aufnehmen dürfen ohne Rückfrage nur grim (Screenshots), hyprlock (Bild
-- hinter dem Sperrbildschirm) und das Portal (Bildschirmfreigabe, fragt selbst, was geteilt
-- wird). Will ein anderes Programm den Bildschirm, fragt Hyprland nach. Plugins sind
-- gesperrt. Gilt erst nach dem nächsten Anmelden, nicht schon nach `hyprctl reload`.
-- Grenzen: README → Hyprland-Berechtigungen
hl.config({ ecosystem = { enforce_permissions = true } })
for _, path in ipairs(trusted) do
    hl.permission(path, "screencopy", "allow")
    hl.permission(path, "cursorpos", "allow") -- Mauszeiger mit aufnehmen
end
hl.permission(".*", "plugin", "deny")


---- MONITORE ----
-- Alle Monitore: bevorzugte Auflösung, automatische Position. Damit werden angesteckte
-- Bildschirme samt Auflösung von selbst erkannt (in einer VM: passend zum Fenster).
-- Fest einstellen (Namen: `hyprctl monitors`):
-- hl.monitor({ output = "DP-1", mode = "2560x1440@165", position = "0x0", scale = 1 })
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- Per Klick gespeicherte Einstellungen (Super + I → Bildschirme, nwg-displays) gelten
-- vor den Standardwerten oben. Fehlt die Datei, bleibt es bei der Automatik.
pcall(function()
    dofile(os.getenv("HOME") .. "/.config/hypr/monitors.lua")
end)


---- UMGEBUNG ----
hl.env("XCURSOR_THEME", cursor.theme)
hl.env("XCURSOR_SIZE", tostring(cursor.size))
hl.env("HYPRCURSOR_SIZE", tostring(cursor.size))


---- AUSSEHEN & EINGABE ----
-- Stil: Glas (Glassmorphism). Fenster liegen eng beieinander, nur leicht gerundet, mit
-- Farbverlauf-Rand am aktiven und feiner heller Glaskante an den anderen. Inaktive Fenster
-- werden durchscheinend und zeigen den Hintergrund unscharf (Blur), ebenso Terminal, Waybar,
-- Launcher und Benachrichtigungen.
hl.config({
    general = {
        gaps_in     = 3, -- 6 px zwischen zwei Fenstern
        gaps_out    = 6, -- zum Bildschirmrand und zur Waybar
        border_size = 2,
        col = {
            active_border   = { colors = { theme.active, theme.active2 }, angle = 45 },
            inactive_border = theme.inactive,
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 6,
        inactive_opacity = 0.85, -- Glas: inaktive Fenster lassen den unscharfen Hintergrund durch
        dim_inactive     = true,
        dim_strength     = 0.05,
        dim_special      = 0.35, -- Scratchpad (Super + S): Rest abdunkeln
        shadow = {               -- klein, damit er bei engen Lücken nicht auf Nachbarn fällt
            enabled        = true,
            range          = 12,
            render_power   = 3,
            offset         = { 0, 3 },
            color          = theme.shadow,
            color_inactive = theme.shadowInactive,
        },
        glow = {                 -- feines Leuchten in Akzentfarbe am aktiven Fenster
            enabled        = not vm,
            range          = 6,
            render_power   = 3,
            color          = theme.glow,
            color_inactive = theme.none,
        },
        blur = {                 -- Milchglas hinter allen durchscheinenden Flächen
            enabled           = true,
            size              = vm and 4 or 8,
            passes            = vm and 1 or 3,
            noise             = 0.02,
            contrast          = 0.95,
            brightness        = 0.9,
            vibrancy          = 0.2,
            vibrancy_darkness = 0.3,
            popups            = true, -- Rechtsklick-Menüs
            special           = not vm,
        },
    },

    animations = { enabled = true },

    dwindle = { preserve_split = true },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        animate_manual_resizes   = true,
    },

    cursor = {
        hide_on_key_press = true, -- Mauszeiger beim Tippen ausblenden
        inactive_timeout  = 8,
        -- In VMs zeichnet der Grafiktreiber den Hardware-Zeiger oft falsch oder gar nicht
        no_hardware_cursors = vm,
    },

    input = {
        kb_layout          = "de",
        follow_mouse       = 1,
        sensitivity        = 0,
        numlock_by_default = true,
    },
})


---- ANIMATIONEN ----
-- Federkurve wie bei macOS/iOS: schnell, schwingt minimal nach (Dämpfung ≈ 0,8 der kritischen)
hl.curve("feder", { type = "spring", mass = 1, stiffness = 140, damping = 19 })
-- Sanft abbremsen (Öffnen, Wechseln) / sanft beschleunigen (Schließen)
hl.curve("weich", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.0 } } })
hl.curve("raus",  { type = "bezier", points = { { 0.3, 0.0 }, { 0.8, 0.15 } } })

-- speed = Dauer in Zehntelsekunden
hl.animation({ leaf = "global",           enabled = true, speed = 6, bezier = "weich" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 5, spring = "feder", style = "popin 85%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 3, bezier = "raus",  style = "popin 85%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 5, spring = "feder" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 4, bezier = "weich", style = "popin 90%" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2, bezier = "raus",  style = "fade" })
hl.animation({ leaf = "fade",             enabled = true, speed = 4, bezier = "weich" })
hl.animation({ leaf = "fadeDim",          enabled = true, speed = 6, bezier = "weich" })
hl.animation({ leaf = "border",           enabled = true, speed = 8, bezier = "weich" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 5, bezier = "weich", style = "slidefade 12%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "weich", style = "slidefadevert 20%" })


---- TASTENKÜRZEL ----
local mod = "SUPER"

-- Programme
hl.bind(mod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + SHIFT + RETURN", hl.dsp.exec_cmd(terminal2))
hl.bind(mod .. " + I",      hl.dsp.exec_cmd("einstellungen")) -- Bildschirme, Ton, Netzwerk, VPN
hl.bind(mod .. " + A",      hl.dsp.exec_cmd("kontrollzentrum")) -- Zahnrad-Menü: Kamera, Mikrofon, VPN, Regler …
hl.bind(mod .. " + SPACE",  hl.dsp.exec_cmd(menu))
hl.bind(mod .. " + E",      hl.dsp.exec_cmd(fileManager))
hl.bind(mod .. " + B",      hl.dsp.exec_cmd(browser))

-- Fenster
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + P", hl.dsp.window.pseudo())
hl.bind(mod .. " + J", hl.dsp.layout("togglesplit"))

-- Sitzung
hl.bind(mod .. " + L",         hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
hl.bind(mod .. " + Escape",    hl.dsp.exec_cmd("powermenu")) -- Sperren/Abmelden/Neustart/…
-- Notabschaltung: sofort aus, auch auf dem Sperrbildschirm (modules/security/emergency.nix)
hl.bind(mod .. " + CTRL + ALT + Escape", hl.dsp.exec_cmd("systemctl start --no-block emergency-poweroff.service"), { locked = true })

-- Screenshots: Druck = Bereich, Shift+Druck = ganzer Bildschirm, Super+Druck = Bereich als Datei
hl.bind("Print",           hl.dsp.exec_cmd('grim -g "$(slurp)" - | wl-copy && notify-send "Screenshot" "Bereich kopiert"'))
hl.bind("SHIFT + Print",   hl.dsp.exec_cmd('grim - | wl-copy && notify-send "Screenshot" "Bildschirm kopiert"'))
hl.bind(mod .. " + Print", hl.dsp.exec_cmd('mkdir -p ~/Pictures/Screenshots && f=~/Pictures/Screenshots/$(date +%F_%H-%M-%S).png && grim -g "$(slurp)" "$f" && notify-send "Screenshot gespeichert" "$f"'))

-- Fokus wechseln / Fenster verschieben mit den Pfeiltasten
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. dir,         hl.dsp.focus({ direction = dir }))
    hl.bind(mod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }))
end

-- Workspaces 1–10 (Taste 0 = Workspace 10)
for i = 1, 10 do
    local key = i % 10
    hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scratchpad
hl.bind(mod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Mausrad blättert durch Workspaces
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Fenster mit der Maus bewegen (links) / skalieren (rechts)
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Lautstärke & Medien (funktionieren auch im Sperrbildschirm)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
hl.bind("XF86AudioNext",        hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause",       hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })


---- FENSTERREGELN ----
hl.window_rule({
    -- Maximieren-Anfragen von Apps ignorieren (Tiling bleibt erhalten)
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    -- Behebt Drag-&-Drop-Probleme mit XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

hl.window_rule({
    -- Einstellungs- und Hilfsfenster schweben mittig, statt den Bildschirm zu teilen
    -- (Ton, Netzwerk, Bildschirme, Datei-Dialoge, Passwortabfragen)
    name   = "float-utilities",
    match  = { class = "^(com.saivert.pwvucontrol|nm-connection-editor|nwg-displays|xdg-desktop-portal-gtk|.*polkit.*)$" },
    float  = true,
    center = true,
})

hl.window_rule({
    -- Passwortabfragen: Rest des Bildschirms abdunkeln
    name       = "dim-polkit",
    match      = { class = "^(.*polkit.*)$" },
    dim_around = true,
})

hl.window_rule({
    -- Videos und Bilder bleiben auch ohne Fokus deckend (kein Glas-Effekt)
    name   = "opaque-media",
    match  = { class = "^(mpv|imv)$" },
    opaque = true,
})


---- LAYER (Leiste, Launcher, Benachrichtigungen) ----
-- Unschärfe (Glas) hinter den durchscheinenden Flächen; ganz transparente Pixel (Rand um
-- die Benachrichtigungen) bleiben ausgespart.
for _, ns in ipairs({ "waybar", "launcher", "notifications", "kontrollzentrum" }) do
    hl.layer_rule({
        name         = "blur-" .. ns,
        match        = { namespace = "^" .. ns .. "$" },
        blur         = true,
        ignore_alpha = 0.2,
    })
end

hl.layer_rule({
    -- Launcher, Power- und Einstellungs-Menü (alle Fuzzel): Rest abdunkeln, wie Spotlight
    name       = "dim-launcher",
    match      = { namespace = "^launcher$" },
    dim_around = true,
})

hl.layer_rule({
    name      = "slide-notifications",
    match     = { namespace = "^notifications$" },
    animation = "slide right",
})

hl.layer_rule({
    -- Kontrollzentrum (Zahnrad in der Waybar, Super + A): klappt unter der Leiste herunter
    name      = "slide-kontrollzentrum",
    match     = { namespace = "^kontrollzentrum$" },
    animation = "slide top",
})
