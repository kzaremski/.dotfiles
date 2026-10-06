-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- Re-apply the display rules when a monitor appears or vanishes.
--
-- monitors.lua picks the workspace split from which VE248 serials are attached,
-- but Hyprland only evaluates that at config load. This dock drops a panel as
-- it heats up, which leaves 6-10 pinned to a monitor that is gone: still
-- holding their windows, still answering SUPER+6..0, displayed nowhere.
--
-- The watcher listens on Hyprland's event socket and reloads once the hotplug
-- stream settles, so the surviving panel takes all ten on its own -- and the
-- split is restored when the second one comes back.
--
-- exec_on_start rather than launch_on_start: the latter wraps the command in
-- `uwsm-app --`, which is for launching applications, not a small daemon.
o.exec_on_start("omarchy-monitor-watch")

-- Put the bar back on top and opaque on every config load.
--
-- The stock Omarchy bar is configured by mouse gesture: dragging empty bar
-- space (or a 200ms press-and-hold) moves it to another screen edge, and a
-- double-left-click on empty center space toggles transparency. Both write
-- shell.json immediately, and a stray flick of the mouse is enough to do it.
-- There is no setting to disable the gestures -- Bar.qml reads only position,
-- transparent, centerAnchor and layout, and `omarchy bar` exposes no lock
-- (checked on Hyprland 0.56.2 / Omarchy 2026-10-05). Cloning and patching the
-- bar was tried and abandoned: it forks 4085 lines of actively-developed QML.
--
-- So instead of preventing the gesture, undo its two destructive effects.
-- Deliberately narrow: it resets ONLY position and transparency, and never
-- touches bar.layout, so dragging widgets around to reorder them still works
-- and still persists.
--
-- Top level rather than inside hl.on("hyprland.start"): the Lua config is
-- re-evaluated on every `hyprctl reload`, so this also fires on SUPER+SHIFT+R
-- and on the omarchy-monitor-watch reload above.
hl.exec_cmd("omarchy-bar-restore")
