pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Session actions: every way of leaving the session goes through
// hyprshutdown, which closes apps gracefully, exits Hyprland, then runs
// the post command. Set dryRun to see the shutdown screen without
// closing anything.
Singleton {
    id: root

    property bool dryRun: false

    function shutdown()          { run("Shutting down...", "shutdown -P 0") }
    function reboot()            { run("Restarting...", "reboot") }
    function rebootIntoWindows() { run("Restarting into Windows...", "systemctl reboot --boot-loader-entry=auto-windows") }
    function logout()            { run("Logging out...", "") }

    function run(label, postCmd) {
        let cmd = `hyprshutdown -t '${label}'`
        if (postCmd) cmd += ` -p '${postCmd}'`
        if (dryRun) cmd += " --dry-run"
        // Dispatch through Hyprland so the command outlives this shell.
        // The config is Lua, so dispatch takes a Lua expression.
        Hyprland.dispatch(`hl.dsp.exec_cmd("${cmd}")`)
    }
}
