require("~/.config/hypr/variables/base.lua")
require("~/.config/hypr/variables/programs.lua")

--hl.bind(mainMod.."", )

-- Apps
hl.bind(MainMod.."RETURN", hl.dsp.exec_cmd(Terminal))
hl.bind(MainMod.."SHIFT + E", hl.dsp.exec_cmd(FileManager))
hl.bind(MainMod.."SHIFT + B", hl.dsp.exec_cmd(Browser))
hl.bind(MainMod.."SHIFT + K", hl.dsp.exec_cmd(PassMan))
hl.bind(MainMod.."SHIFT + C", hl.dsp.exec_cmd(CodeEditor))
hl.bind(MainMod.."SHIFT + D", hl.dsp.exec_cmd("discord"))
hl.bind(MainMod.."SHIFT + P", hl.dsp.exec_cmd("hyprpicker"))

-- Clipboard History
hl.bind(MainMod.."V", hl.dsp.exec_cmd("cliphist list | rofi -dmenu | cliphist decode | wl-copy"))

-- Wallpaper picker (quickshell/Wallpaper.qml)
hl.bind(MainMod.."W", hl.dsp.exec_cmd("qs -p ~/.config/quickshell ipc call wallpaper toggle"))
hl.bind(MainMod.."SHIFT + W", hl.dsp.exec_cmd("qs -p ~/.config/quickshell ipc call wallpaper random"))

-- ROFI
hl.bind(MainMod.."CTRL + RETURN", hl.dsp.exec_cmd("rofi -show drun")) 
hl.bind(MainMod.."ALT + RETURN", hl.dsp.exec_cmd("rofi -terminal kitty -show ssh"))
hl.bind(MainMod.."SHIFT + RETURN", hl.dsp.exec_cmd("rofi -show window"))
hl.bind(MainMod.."SHIFT + SEMICOLON", hl.dsp.exec_cmd("rofi -modi emoji -show emoji"))

-- Hyprshot
hl.bind(MainMod.." + CTRL + M", hl.dsp.exec_cmd("hyprshot -m region -z -o ~/Pictures/Screenshots"))

-- Close & Kill
hl.bind(MainMod.."Q", hl.dsp.window.close())
hl.bind(MainMod.."K", hl.dsp.window.kill())

-- Float & Fullscreen
hl.bind(MainMod.."T", hl.dsp.window.float())
hl.bind(MainMod.."F", hl.dsp.window.fullscreen())

-- Window drag & resize
hl.bind(MainMod.."mouse:272", hl.dsp.window.drag(), { mouse = true})
hl.bind(MainMod.."mouse:273", hl.dsp.window.resize(), { mouse = true})

-- Hyprsunset
hl.bind(MainMod.."CTRL + B", hl.dsp.exec_cmd("hyprctl hyprsunset identity"))
hl.bind(MainMod.."CTRL + mouse_down", hl.dsp.exec_cmd("hyprctl hyprsunset temperature -500"))
hl.bind(MainMod.."CTRL + mouse_up", hl.dsp.exec_cmd("hyprctl hyprsunset temperature +500"))