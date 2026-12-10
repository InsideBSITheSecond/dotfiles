pragma Singleton

import QtQuick
import Quickshell

// The shell's look. Colours follow the Qt system palette (your Qt/KDE
// colour scheme), so restyling happens there, not here.
Singleton {
    id: root

    SystemPalette { id: pal; colorGroup: SystemPalette.Active }

    // ── Colours ────────────────────────────────────────────────
    readonly property color text: pal.text
    readonly property color subtext: pal.placeholderText
    readonly property color panel: pal.midlight      // bar background
    readonly property color surface: pal.window      // bar sections
    readonly property color accent: pal.highlight
    readonly property color onAccent: pal.highlightedText
    // The palette has no error role; a fixed red reads on light and dark.
    readonly property color urgent: "#e5534b"
    // Tooltips invert the surface (SystemPalette has no tooltip roles).
    readonly property color tooltip: pal.windowText
    readonly property color onTooltip: pal.window

    // ── Type ───────────────────────────────────────────────────
    // A Nerd Font, because the bar's icons are Nerd Font glyphs.
    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
    readonly property int fontSizeSmall: 11

    // ── Shape & motion ─────────────────────────────────────────
    readonly property int rounding: 3
    readonly property int islandRadius: 8
    readonly property int islandHeight: 26
    readonly property int animMs: 200
    readonly property list<real> animCurve: [0.34, 0.80, 0.34, 1.00, 1, 1]

    // `amount` 0 = unchanged, 1 = fully transparent.
    function transparentize(color, amount) {
        const c = Qt.color(color)
        return Qt.rgba(c.r, c.g, c.b, c.a * (1 - amount))
    }
}
