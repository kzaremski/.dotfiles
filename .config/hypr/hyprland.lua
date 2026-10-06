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
-- o.window("qemu", { workspace = "5" })

-- ---------------------------------------------------------------------------
-- DaVinci Resolve: stop dropdown menus closing when the mouse moves.
--
-- Resolve runs on XWayland (its bundled Qt has no Wayland plugin -- see
-- hypr/monitors.lua notes and the resolve context file). Its menus are X11
-- override-redirect surfaces, NOT Wayland xdg_popups, so Hyprland never
-- treats them as popups and its popup-parent refocus path never fires for
-- them (verified: 0 "Refocused popup parent window" lines in hyprland.log).
--
-- With input:follow_mouse = 1 (Omarchy's default, see
-- /usr/share/omarchy/default/hypr/input.lua) any pointer motion refocuses the
-- window under the cursor. The menu is unmanaged, so the window under the
-- cursor resolves to Resolve's main window; focusing it sends FocusOut to
-- Qt's menu grab and Qt closes the menu.
--
-- Omarchy's own apps/davinci-resolve.lua already sets stay_focused = true,
-- which saves the *managed* dialogs ("Change Clip Duration" etc.) but cannot
-- reach override-redirect menus, since window rules don't apply to unmanaged
-- X11 surfaces. no_follow_mouse works instead because it applies to the
-- window that would wrongly steal focus.
--
-- Same fix Omarchy ships for JetBrains IDEs, which break identically:
--   /usr/share/omarchy/default/hypr/apps/jetbrains.lua
--
-- Trade-off: Resolve no longer takes focus on hover -- click it to focus.
-- Negligible here because it runs fullscreen.
o.window(".*[Rr]esolve.*", { no_follow_mouse = true })
