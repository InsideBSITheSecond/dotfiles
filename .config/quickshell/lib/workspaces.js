.pragma library

// Workspace slots: each monitor owns ten workspaces, reached with
// SUPER+1..9 and SUPER+0. split-monitor-workspaces numbers them
// monitorId * 10 + slot, so slot 10 on monitor 1 is workspace 20.

var SLOTS_PER_MONITOR = 10

function slotLabel(slot) {
    return slot === SLOTS_PER_MONITOR ? "0" : String(slot)
}

function workspaceId(monitorId, slot) {
    return monitorId * SLOTS_PER_MONITOR + slot
}

// "focused" | "shown" | "urgent" | "occupied" | "empty"
// A focused or shown slot outranks urgent: once you are looking at it,
// it no longer needs attention.
function stateOf(w) {
    if (!w) return "empty"
    if (w.focused) return "focused"
    if (w.active) return "shown"
    if (w.urgent) return "urgent"
    return w.windowCount > 0 ? "occupied" : "empty"
}

// workspaces: [{ id, focused, active, urgent, windowCount }] (any monitor)
// returns the monitor's ten slots in key order (1..9, 0):
//   [{ slot, id, label, state }]
function slotsFor(monitorId, workspaces) {
    const byId = {}
    for (const w of workspaces) byId[w.id] = w
    const slots = []
    for (let slot = 1; slot <= SLOTS_PER_MONITOR; slot++) {
        const id = workspaceId(monitorId, slot)
        slots.push({ slot: slot, id: id, label: slotLabel(slot), state: stateOf(byId[id]) })
    }
    return slots
}
