import QtQuick
import QtTest
import "../lib/workspaces.js" as Slots

TestCase {
    name: "WorkspaceSlots"

    function ws(id, extra) {
        return Object.assign({ id: id, focused: false, active: false, urgent: false, windowCount: 0 }, extra || {})
    }

    function test_tenth_slot_is_labelled_zero() {
        compare(Slots.slotLabel(10), "0")
        compare(Slots.slotLabel(3), "3")
    }

    function test_ids_follow_monitor_blocks() {
        compare(Slots.workspaceId(0, 1), 1)
        compare(Slots.workspaceId(1, 10), 20)
        compare(Slots.workspaceId(2, 3), 23)
    }

    function test_always_ten_slots_in_key_order() {
        const slots = Slots.slotsFor(1, [])
        compare(slots.length, 10)
        compare(slots.map(s => s.label).join(""), "1234567890")
        compare(slots[0].id, 11)
        compare(slots[9].id, 20)
    }

    function test_only_this_monitors_workspaces_count() {
        const slots = Slots.slotsFor(0, [ws(1, { windowCount: 2 }), ws(11, { focused: true })])
        compare(slots[0].state, "occupied")
        verify(slots.every(s => s.state !== "focused"))
    }

    function test_state_precedence() {
        compare(Slots.stateOf(ws(1, { focused: true, active: true, urgent: true, windowCount: 1 })), "focused")
        compare(Slots.stateOf(ws(1, { active: true, urgent: true })), "shown")
        compare(Slots.stateOf(ws(1, { urgent: true })), "urgent")
        compare(Slots.stateOf(ws(1, { windowCount: 3 })), "occupied")
        compare(Slots.stateOf(ws(1)), "empty")
        compare(Slots.stateOf(undefined), "empty")
    }
}
