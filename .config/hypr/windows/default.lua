-- Ignore maximize requests from apps. You'll probably like this.
hl.window_rule({
  name = "suppress-maximize",
  match = { class = ".*" },
  suppress_event = "maximize",
})

-- Fix some dragging issues with XWayland
hl.window_rule({
  name = "fix-xwayland-drags",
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

-- XWayland only
hl.window_rule({
  name = "xwayland-float",
  match = { xwayland = true },
  float = true,
})
hl.window_rule({
  name = "xwayland-border-color",
  match = { xwayland = true },
  border_color = "rgb(ee1122)",
})
-- hl.window_rule({ match = { xwayland = true }, border_size = 8 })

-----------------------
-- Tags Definition
-----------------------

-- Floating & Pinned windows
hl.window_rule({
  name  = "FloatPin",
  match = { tag = "floatpin" },
  float = true,
  pin   = true,
})

-- Floating windows
hl.window_rule({
  name  = "Float",
  match = { tag = "float" },
  float = true,
})

-- Unfocused rendering windows
hl.window_rule({
  name  = "BackRender",
  match = { tag = "backrender" },
  render_unfocused = true,
})

hl.window_rule({
  name  = "VideoGame",
  match = { tag = "game" },
  float = true,
  render_unfocused = true,
})

-----------------------
-- Assignation
-----------------------

hl.window_rule({ match = { class = "org.keepassxc.KeePassXC" },       tag = "+floatpin" })
hl.window_rule({ match = { class = "unknown" },                       tag = "+floatpin" })
hl.window_rule({ match = { class = "org.pulseaudio.pavucontrol" },    tag = "+floatpin" })

hl.window_rule({ match = { class = "com.nextcloud.desktopclient.nextcloud" }, tag = "+float" })
hl.window_rule({ match = { title = "No Title Yet" }, tag = "+float" }) -- EternityCore Sub-Windows

hl.window_rule({ match = { initial_class = ".*Minecraft.*" },    tag = "+game" })
hl.window_rule({ match = { initial_class = ".*New Horizons.*" }, tag = "+game" })
hl.window_rule({ match = { title = "^(WAKFU)" },                 tag = "+game" })

-- Dwarf Fortress
hl.window_rule({ match = { class = "steam_app_975370" }, tag = "+float +backrender" })
hl.window_rule({ match = { class = "steam_app_975370" }, size = { 1920, 1080 } })

hl.window_rule({ match = { class = "discord" }, tag = "-float" })

hl.config({
  xwayland = {
    force_zero_scaling = true,
  },
})