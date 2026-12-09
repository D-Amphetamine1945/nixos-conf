---------------------------------------------------------------------------
-- Hyprland-Konfiguration (Lua, Hyprland >= 0.55)
-- Doku:   https://wiki.hypr.land/configuring/
-- `theme` und `cursor` werden oben von Nix eingefügt (theme/gogh.nix).
---------------------------------------------------------------------------


---- PROGRAMME ----
local terminal    = "ghostty"
local terminal2   = "foot" -- Ersatz, falls Ghostty nicht startet
local fileManager = "pcmanfm"
local menu        = "fuzzel"
local browser     = "brave"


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
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 10,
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
        rounding       = 8,
        rounding_power = 2,
        shadow = {
            enabled      = true,
            range        = 8,
            render_power = 3,
            color        = theme.shadow,
        },
        blur = {
            enabled  = true,
            size     = 4,
            passes   = 2,
            vibrancy = 0.17,
        },
    },

    animations = { enabled = true },

    dwindle = { preserve_split = true },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },

    input = {
        kb_layout          = "de",
        follow_mouse       = 1,
        sensitivity        = 0,
        numlock_by_default = true,
    },
})


---- TASTENKÜRZEL ----
local mod = "SUPER"

-- Programme
hl.bind(mod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + SHIFT + RETURN", hl.dsp.exec_cmd(terminal2))
hl.bind(mod .. " + I",      hl.dsp.exec_cmd("einstellungen")) -- Bildschirme, Ton, Netzwerk, VPN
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
    name  = "float-audio-mixer",
    match = { class = "^(com.saivert.pwvucontrol)$" },
    float = true,
})
