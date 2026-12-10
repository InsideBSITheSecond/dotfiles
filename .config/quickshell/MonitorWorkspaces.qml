import QtQuick
import Quickshell
import Quickshell.Hyprland
import "lib/workspaces.js" as Slots

// The workspace slots of one screen, ready to draw:
//   slots: [{ slot, id, label, state }]   activate(slot)
QtObject {
    id: root
    required property ShellScreen screen

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

    readonly property var slots: monitor
        ? Slots.slotsFor(monitor.id, Hyprland.workspaces.values.map(w => ({
              id: w.id,
              focused: w.focused,
              active: w.active,
              urgent: w.urgent,
              windowCount: w.toplevels.values.length,
          })))
        : []

    function activate(slot) {
        if (!monitor) return
        // The config is Lua, so dispatch takes a Lua expression.
        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${Slots.workspaceId(monitor.id, slot)} })`)
    }
}
