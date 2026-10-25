-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Symbols picker (non-emoji: ™ © ° — ∑ → etc).
-- Omarchy's built-in picker on SUPER+CTRL+E is emoji-only; the symbol rows are
-- defined in ~/.config/omarchy/extensions/omarchy-menu.jsonc.
-- SUPER+CTRL+U because S/E and most other CTRL combos are already bound.
o.bind("SUPER + CTRL + U", "Symbols", "omarchy-menu summon trigger.symbols")

-- Krusader, the twin-panel file manager, on the file-manager key.
--
-- Omarchy binds SUPER+SHIFT+F to nautilus by default. Three file managers now
-- share the F keys, one each:
--   SUPER + SHIFT + F         Krusader -- twin-panel, the everyday one
--   SUPER + CTRL + SHIFT + F  yazi     -- TUI, when a terminal is in hand
--   SUPER + ALT + SHIFT + F   nautilus -- Omarchy's own "File manager (cwd)"
--
-- nautilus keeps that last key rather than a new one, and is kept deliberately:
-- it does gvfs mounting/unmounting and shows Nextcloud sync-status overlays,
-- neither of which the other two can do, and it stays the inode/directory
-- handler regardless of which key launches it.
--
-- Krusader is Qt6/KF6 and runs NATIVE WAYLAND here -- verified xwayland=false,
-- class org.kde.krusader -- so unlike KeePassXC it needs no QT_SCALE_FACTOR
-- wrapper. Qt6 reads each output's scale itself, so it follows the internal
-- panel at 2 and the docked VE248s at 1 without being relaunched.
--
-- focus matches the APP-ID, not the title: krusader rewrites its title to the
-- current path as you navigate, so a "^Krusader$" title pattern would stop
-- matching after the first directory change. The class never changes.
-- omarchy-launch-or-focus wraps the pattern in \b...\b, which the dots in the
-- app-id satisfy.
--
-- Launched through ~/.local/bin/krusader-breeze-icons, which gives it KDE's
-- Breeze icons instead of the desktop's Yaru set. Yaru has no artwork for the
-- KDE action names Krusader's toolbar uses, and the fallback that fills the
-- gaps is always LIGHT Breeze, so half the toolbar was dark strokes on a dark
-- bar. The wrapper has the full diagnosis, including the two fixes that look
-- obvious and do nothing. ~/.local/share/applications/org.kde.krusader.desktop
-- points at the same wrapper so a menu launch matches this key.
hl.unbind("SUPER + SHIFT + F")
o.bind(
  "SUPER + SHIFT + F",
  "File manager (Krusader)",
  { launch = "krusader-breeze-icons", focus = "org\\.kde\\.krusader" }
)

-- yazi moves off SUPER+SHIFT+F to make room for Krusader.
--
-- { tui = ... } routes through omarchy-launch-tui -> xdg-terminal-exec, and
-- ~/.config/xdg-terminals.list lists foot.desktop first, so this opens in foot.
-- focus = true picks omarchy-launch-or-focus-tui, so pressing the key again
-- raises the existing window (app-id org.omarchy.yazi) instead of stacking new
-- ones. yazi has its own tabs (t) when more than one pane is wanted.
o.bind("SUPER + CTRL + SHIFT + F", "File manager (yazi)", { tui = "yazi", focus = true })

-- Reload the Hyprland config without logging out.
--
-- Needed in particular after docking: monitors.lua gates the workspace pinning
-- on the dock's EDID, and that gate is only evaluated at config load. Plug the
-- dock in, hit this, and workspaces 1-5 / 6-10 pin to the two VE248s.
-- Also re-reads scale/transform, bindings, window rules and look-and-feel.
o.bind(
  "SUPER + SHIFT + R",
  "Reload Hyprland config",
  -- Outer DOUBLE quotes: o.notify single-quotes the message, and single quotes
  -- do not nest, so 'sh -c \'... \'msg\'\'' truncates it to the first word.
  'sh -c "hyprctl reload && ' .. o.notify("Hyprland config reloaded") .. '"' 
)

-- Rescue floating windows that have drifted off every screen.
--
-- A floating window holds absolute pixel coordinates, so unplugging a monitor
-- or changing the layout can leave one parked entirely in negative space: it
-- still shows in `hyprctl clients` and still takes keyboard focus, but no
-- monitor covers those coordinates so the mouse can never reach it. Happened
-- with Forza, which sat at x=-1760 after the internal panel went away.
--
-- Centres every floating window on the current workspace; pass --all to sweep
-- every workspace. Fullscreen windows are skipped -- Hyprland's center
-- dispatcher only acts on floating ones.
-- The script raises its own notification (--notify) rather than being wrapped
-- in `sh -c "... && " .. o.notify(...)`: o.notify single-quotes its message,
-- and nesting that inside a single-quoted sh -c ends the outer quote early, so
-- only the first word survives as the message.
o.bind("SUPER + CTRL + G", "Gather floating windows", "omarchy-center-floating --notify")

-- Passwords: KeePassXC.
--
-- Omarchy's default on this key (bindings/applications.lua:20) launches a
-- different password manager, which is not installed here, so the key only
-- offered to install it. KeePassXC is the password manager on this machine;
-- the default's installer row is also hidden from the menu in
-- omarchy/extensions/omarchy-menu.jsonc.
--
-- Launched through ~/.local/bin/keepassxc-scaled, not keepassxc directly:
-- KeePassXC is pinned to XWayland (native Wayland breaks its clicks when
-- tiled) and Omarchy sets xwayland:force_zero_scaling, so it must scale itself
-- via QT_SCALE_FACTOR read from the focused monitor. See the wrapper's header.
--
-- focus matches the X11 class "KeePassXC", NOT the Wayland app-id
-- org.keepassxc.KeePassXC -- it runs on XWayland, so the class is what
-- Hyprland sees. Verified against a live window. This makes the key
-- launch-or-focus, so pressing it again raises the existing window rather
-- than stacking instances (KeePassXC is single-instance anyway, and a second
-- launch would otherwise just re-prompt).
hl.unbind("SUPER + SHIFT + SLASH")
o.bind("SUPER + SHIFT + SLASH", "Passwords (KeePassXC)",
  { launch = "keepassxc-scaled", focus = "^KeePassXC$" })

-- fzf file picker: choose a file, open it in its default app, close the picker.
--
-- Displaces Omarchy's "Tiled full screen"
-- (omarchy-hyprland-window-tiled-fullscreen-toggle). Plain full screen stays
-- on SUPER+F and full width on SUPER+ALT+F, so only the tiled variant is lost.
--
-- { tui = ... } routes through omarchy-launch-tui -> xdg-terminal-exec, and
-- ~/.config/xdg-terminals.list lists foot.desktop first, so this opens in foot
-- under app-id org.omarchy.fzf-open (floated in hypr/hyprland.lua). No
-- focus = true here, unlike the yazi binding above: this picker is one-shot
-- and exits, so there is never an existing window worth raising.
--
-- Omarchy's own dmenu (omarchy-menu-select) cannot do this job -- it passes
-- every option as one JSON argv payload, and $HOME's file list is ~9.7 MB
-- against a 2 MiB ARG_MAX. fzf streams instead. See fzf-open's header.
hl.unbind("SUPER + CTRL + F")
o.bind("SUPER + CTRL + F", "Open file (fzf)", { tui = "fzf-open" })

-- Free a stuck pointer grab: cursor moves but clicks land nowhere.
--
-- Happens two ways, and both need a REAL pointer event to clear -- a
-- synthetic focus change does nothing:
--   * a mouse replugged, or moved between dock ports, never gets pointer
--     focus, so buttons have no surface to go to;
--   * a fullscreen XWayland game (Project Zomboid, Resolve popups) holds a
--     grab and keeps it after focus leaves. hyprwm/Hyprland#3342, still open.
--
-- Touching the built-in touchpad works but means opening the lid. This emits
-- the same thing from a virtual uinput pointer, so it works from the keyboard
-- with the lid shut.
o.bind("SUPER + CTRL + M", "Unstick mouse", "omarchy-unstick-mouse")
