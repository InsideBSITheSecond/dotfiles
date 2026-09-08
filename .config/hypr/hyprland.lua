local mainMod = "SUPER"

local status, value = pcall(require, "maybe-nonexistent")
if status then
  print("successfully loaded module, it returned:", value)
else
  print("failed to load module, its error message was:", value)
end

require("~/.config/hypr/autostart/default.lua")

require("~/.config/hypr/env/default.lua")

require("~/.config/hypr/monitors/default.lua")

require("~/.config/hypr/keybinds/default.lua")

require("~/.config/hypr/input.lua")

require("~/.config/hypr/plugins.lua")

require("~/.config/hypr/variables/graphics/default-graphics.lua")

require("~/.config/hypr/windows/default.lua")