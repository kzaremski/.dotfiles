-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Add any other personal Hyprland configuration below.

-- ---------------------------------------------------------------------------
-- ---------------------------------------------------------------------------
-- DaVinci Resolve: let context menus and submenus stay open.
--
-- Omarchy's apps/davinci-resolve.lua gives stay_focused = true to EVERY window
-- matching class .*[Rr]esolve.*, exempting only the titles
-- "^DaVinci Resolve( Studio)? - .+$" and "Project Manager". Resolve's menus
-- are titled "resolve", so they inherited a focus-pinning rule meant for
-- dialogs and died ~400ms after opening, every time.
--
-- Measured, not guessed. Resolve runs on XWayland, but its menus are MANAGED
-- windows -- Hyprland emits openwindow/closewindow for them (class "resolve",
-- title "resolve", floating, e.g. 164x30). They never received focus at all:
-- focusHistoryID stayed 0 on the main window for each menu's whole life, so
-- nothing was stealing focus. Lifetimes before: 381/398/422/402 ms -- a hard
-- ceiling. After: 558/767/903/1117/1630/2193/10591 ms. User-confirmed working.
--
-- Two earlier theories were WRONG and are recorded so they are not retried:
--   * no_follow_mouse (focus-follows-mouse stealing focus from an
--     override-redirect surface) -- wrong twice over: the menus are managed,
--     not override-redirect, and nothing steals focus.
--   * cursor.no_warps = true, to stop the knock-on warp below -- it works,
--     but it also suppresses Omarchy's cursor.warp_on_change_workspace = 1
--     (measured: cursor frozen across workspace switches) and it made the
--     window flicker. Reverted.
--
-- KNOWN REMAINING ISSUE: with focus no longer pinned, Resolve re-requests
-- activation on its child windows, and misc.focus_on_activate = true makes
-- Hyprland's CWindow::activate focus AND warp -- so the cursor re-centers on
-- a jittery dialog. Hyprland 0.56.2 has no per-window warp rule (checked the
-- binary's full rule list), so there is no narrow fix available.
-- WORKAROUND: fullscreen the jittery window and the cursor behaves normally.
-- It makes a small dialog fullscreen, which is an acceptable trade.
o.window({ class = ".*[Rr]esolve.*", title = "^resolve$" }, { stay_focused = false })

-- ---------------------------------------------------------------------------
-- ---------------------------------------------------------------------------
-- The SUPER+CTRL+F fzf file picker (~/.local/bin/fzf-open, bound in
-- hypr/bindings.lua). omarchy-launch-tui derives the app-id from the command
-- name, so it is org.omarchy.fzf-open.
--
-- Floated rather than tiled because it is a transient picker: it exists for
-- the two seconds it takes to choose a file and then closes itself, so letting
-- it reflow the tiling layout would shove the real windows around twice. Same
-- treatment Omarchy gives its own transient terminals (apps/localsend.lua).
--
-- Sized RELATIVE TO THE MONITOR, not in fixed pixels. A hardcoded 1100x700
-- was correct at scale 2 (logical 1280x800) and broke the moment the panel
-- went to scale 4: logical space becomes 640x400, so the window overhung every
-- edge and centered at -230,-150 -- half of it off-screen, exactly what
-- omarchy-center-floating exists to rescue. Hyprland evaluates these
-- expressions per monitor, the way apps/webcam-overlay.lua does, so this now
-- follows any scale or rotation change by itself.
o.window(
  "org\\.omarchy\\.fzf-open",
  { float = true, center = true, size = { "(monitor_w*4/5)", "(monitor_h*4/5)" } }
)

-- ---------------------------------------------------------------------------
-- ---------------------------------------------------------------------------
-- Steam: tile the client instead of floating it.
--
-- Omarchy's apps/steam.lua floats everything matching the unanchored class
-- regex "steam", then centers the main window at a fixed 1100x700. Our files
-- load after the defaults and the last matching rule wins, so a later
-- `tile = true` is enough -- nothing in /usr/share/omarchy needs touching.
--
-- Anchored to "^steam$" DELIBERATELY. The stock rule's bare "steam" also
-- matches steam_app_<id>, the class Proton gives game windows, and those
-- should keep floating: a game that opens windowed and gets tiled fights the
-- layout, and anything run under gamescope comes up as class "gamescope"
-- anyway. This changes the client window only.
--
-- `center` and `size` from the stock rule go inert on a tiled window, so they
-- are left in place rather than overridden.
--
-- SIDE EFFECT, recorded so it is not a surprise later: helpers.lua registers
-- every class a `float = true` rule names in o.floating_apps, and
-- workspace-modes.lua turns that list into a `negative:` exclusion from the
-- auto-float rule it applies on floating workspaces. Steam is on the list by
-- way of the stock rule, and `tile = true` does not take it off, so Steam now
-- tiles on a floating workspace too. SUPER + V still floats it by hand.
o.window("^steam$", { tile = true })
