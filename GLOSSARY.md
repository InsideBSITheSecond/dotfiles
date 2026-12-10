# Desktop shell

The Hyprland desktop described by these dotfiles: the compositor setup and the Quickshell bars drawn on top of it.

## Workspaces

**Workspace slot**:
One of the ten workspaces belonging to a single monitor, named by the key that reaches it (1–9, and 0 for the tenth).
_Avoid_: workspace number, workspace id (the id is Hyprland's global number, not the slot)

**Shown slot**:
The **Workspace slot** a monitor is currently displaying. Every monitor has exactly one; the focused monitor's shown slot is the focused one.
_Avoid_: active workspace (Hyprland's name, easily confused with focused)

**Empty slot**:
A **Workspace slot** with no windows on it. Still shown, but dimmed.

## Session

**Session action**:
One of the ways to leave the current session: shut down, reboot, reboot into Windows, or log out.
_Avoid_: power button, power command
