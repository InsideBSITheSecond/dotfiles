package.path = package.path .. ";./?.lua;./?/init.lua"
local smw = require("plugins.split-monitor-workspaces")

require("~/.config/hypr/variables/base.lua")
require("~/.config/hypr/variables/keys.lua")

smw.setup({
    workspace_count = 10, -- This will create 5 persistent workspaces on each monitor at startup
})

for i = 1, smw.get_amount_of_workspaces() do
    local n = tostring(i)
    if n == "10" then n = "0" end -- Optional if you configured 10 workspaces: bind workspace 10 to SUPER + 0
    -- Switch to the Nth workspace on the currently focused monitor.
    hl.bind(MainMod .. " +" .. Keys[i], smw.workspace(n))
    -- Move the active window to the Nth workspace on the currently focused monitor silently (no focus change).
    hl.bind(MainMod .. " + SHIFT +" .. Keys[i], smw.move_to_workspace_silent(n))

    --hl.notification.create({ text = "Binding " ..Keys[i].. " to " .. n , timeout = 15000, icon = "info", font_size = 20 })
end