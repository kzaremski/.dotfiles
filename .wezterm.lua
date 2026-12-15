-- Konstantin Zaremski's WezTerm Configuration
-- Last updated: October 11, 2025

local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- ==================
-- FONT CONFIGURATION
-- ==================

-- Font configuration
config.font = wezterm.font_with_fallback({
  'Terminus (TTF)',  -- font-terminus cask on macOS
})
config.font_size = 14  -- points; 10 is tiny on macOS (matches Ghostty)

-- Font rendering: anti-aliased (WezTerm's defaults). Set both to "Mono" for
-- the crisp, unsmoothed bitmap look.
-- config.freetype_load_target = "Mono"
-- config.freetype_render_target = "Mono"

-- Disable ligatures if they're causing issues
-- config.harfbuzz_features = { 'calt=0', 'clig=0', 'liga=0' }

-- ==================
-- APPEARANCE
-- ==================

-- Use a dark theme similar to macOS Terminal "Pro"
-- Colors based on macOS Pro theme
config.colors = {
  foreground = '#f0f0f0',
  background = '#000000',

  cursor_bg = '#4ae0aa',
  cursor_fg = '#000000',
  cursor_border = '#4ae0aa',

  selection_fg = '#000000',
  selection_bg = '#4ae0aa',

  scrollbar_thumb = '#222222',

  split = '#444444',

  ansi = {
    '#000000',  -- black
    '#cc0000',  -- red
    '#4ae0aa',  -- green (Pro theme green)
    '#d7af5f',  -- yellow
    '#5496ff',  -- blue
    '#c678dd',  -- magenta
    '#00d7ff',  -- cyan
    '#ffffff',  -- white
  },

  brights = {
    '#767676',  -- bright black (gray)
    '#f54444',  -- bright red
    '#5fd787',  -- bright green
    '#ffd75f',  -- bright yellow
    '#5fafd7',  -- bright blue
    '#d787d7',  -- bright magenta
    '#5fd7ff',  -- bright cyan
    '#ffffff',  -- bright white
  },
}

-- Window background opacity and blur (macOS only)
config.window_background_opacity = 0.80
config.macos_window_background_blur = 20

-- ==================
-- WINDOW SETTINGS
-- ==================

-- Open large. In cells, so it scales with font_size; at 14pt this is about
-- 1280x720 points, which fits the Retina panel and the 1080p monitors.
config.initial_cols = 160
config.initial_rows = 48

-- Native macOS decorations
config.window_decorations = "RESIZE"

-- Padding around the terminal content
config.window_padding = {
  left = 8,
  right = 8,
  top = 8,
  bottom = 8,
}

-- ==================
-- TAB BAR
-- ==================

-- Hide tab bar when only one tab is open
config.hide_tab_bar_if_only_one_tab = true

-- Use fancy tab bar (native macOS style)
config.use_fancy_tab_bar = true

-- Tab bar colors
config.window_frame = {
  font = wezterm.font_with_fallback({
    { family = 'Terminus', weight = 'Bold' },
  }),
  font_size = 14.0,
  active_titlebar_bg = '#000000',
  inactive_titlebar_bg = '#000000',
}

-- ==================
-- BEHAVIOR
-- ==================

-- Scrollback
config.scrollback_lines = 10000

-- Cursor (standard non-blinking block)
config.default_cursor_style = 'SteadyBlock'

-- Mouse bindings
config.mouse_bindings = {
  -- Paste on right click
  {
    event = { Down = { streak = 1, button = 'Right' } },
    mods = 'NONE',
    action = wezterm.action.PasteFrom 'Clipboard',
  },
}

-- Cmd+drag moves the window, and the terminal never sees the drag. Bound
-- both with and without mouse reporting, so it also works while a TUI
-- (vim, tmux, htop) has grabbed the mouse. The Down is swallowed so the
-- program doesn't get a stray click; Cmd+click on a link still opens it
-- (that is on the Up event).
for _, reporting in ipairs({ false, true }) do
  table.insert(config.mouse_bindings, {
    event = { Down = { streak = 1, button = 'Left' } },
    mods = 'CMD',
    mouse_reporting = reporting,
    action = wezterm.action.Nop,
  })
  table.insert(config.mouse_bindings, {
    event = { Drag = { streak = 1, button = 'Left' } },
    mods = 'CMD',
    mouse_reporting = reporting,
    action = wezterm.action.StartWindowDrag,
  })
end

-- Cmd+double-click toggles maximize, like double-clicking a macOS title bar
-- (the default "Zoom" action). On macOS, maximize() and restore() both call
-- NSWindow zoom: -- the same thing the title bar does -- but there is no
-- toggle action or is-zoomed query in Lua, so the state is tracked per
-- window. If you resize by hand in between, the next double-click may need
-- a repeat.
local maximized = {}
local toggle_maximize = wezterm.action_callback(function(window, _)
  local id = window:window_id()
  if maximized[id] then
    window:restore()
    maximized[id] = nil
  else
    window:maximize()
    maximized[id] = true
  end
end)

for _, reporting in ipairs({ false, true }) do
  table.insert(config.mouse_bindings, {
    event = { Down = { streak = 2, button = 'Left' } },
    mods = 'CMD',
    mouse_reporting = reporting,
    action = toggle_maximize,
  })
  -- Swallow the release too, so a TUI doesn't see half a click
  table.insert(config.mouse_bindings, {
    event = { Up = { streak = 2, button = 'Left' } },
    mods = 'CMD',
    mouse_reporting = reporting,
    action = wezterm.action.Nop,
  })
end

-- ==================
-- KEY BINDINGS
-- ==================

-- macOS text navigation, the same sequences Ghostty sends (see
-- .config/ghostty/config.ghostty). Readline/zsh emacs bindings:
--   ^A / ^E start/end of line, ^U kill to line start, ^K kill to line end,
--   ESC b / ESC f word back/forward, ESC DEL kill previous word, ESC d next word.
local macos_text_nav = {
  { key = 'LeftArrow',  mods = 'CMD', action = wezterm.action.SendString '\x01' },
  { key = 'RightArrow', mods = 'CMD', action = wezterm.action.SendString '\x05' },
  { key = 'Backspace',  mods = 'CMD', action = wezterm.action.SendString '\x15' },
  { key = 'phys:Delete', mods = 'CMD', action = wezterm.action.SendString '\x0b' }, -- Fn+Cmd+Backspace
  { key = 'LeftArrow',  mods = 'OPT', action = wezterm.action.SendString '\x1bb' },
  { key = 'RightArrow', mods = 'OPT', action = wezterm.action.SendString '\x1bf' },
  { key = 'Backspace',  mods = 'OPT', action = wezterm.action.SendString '\x1b\x7f' },
  { key = 'phys:Delete', mods = 'OPT', action = wezterm.action.SendString '\x1bd' }, -- Fn+Opt+Backspace
}

config.keys = {
  -- Split panes
  {
    key = 'd',
    mods = 'CMD',
    action = wezterm.action.SplitHorizontal { domain = 'CurrentPaneDomain' },
  },
  -- Shift+Enter sends escape sequence (for Claude Code)
  {
    key = 'Enter',
    mods = 'SHIFT',
    action = wezterm.action.SendString '\x1b\r',
  },
  {
    key = 'd',
    mods = 'CMD|SHIFT',
    action = wezterm.action.SplitVertical { domain = 'CurrentPaneDomain' },
  },
  -- Close pane
  {
    key = 'w',
    mods = 'CMD',
    action = wezterm.action.CloseCurrentPane { confirm = true },
  },
  -- Navigate panes
  {
    key = 'LeftArrow',
    mods = 'CMD|ALT',
    action = wezterm.action.ActivatePaneDirection 'Left',
  },
  {
    key = 'RightArrow',
    mods = 'CMD|ALT',
    action = wezterm.action.ActivatePaneDirection 'Right',
  },
  {
    key = 'UpArrow',
    mods = 'CMD|ALT',
    action = wezterm.action.ActivatePaneDirection 'Up',
  },
  {
    key = 'DownArrow',
    mods = 'CMD|ALT',
    action = wezterm.action.ActivatePaneDirection 'Down',
  },
  -- Toggle fullscreen
  {
    key = 'Enter',
    mods = 'CMD|CTRL',
    action = wezterm.action.ToggleFullScreen,
  },
}

-- ==================
-- PERFORMANCE
-- ==================

-- Enable GPU acceleration
config.front_end = "WebGpu"
config.webgpu_power_preference = "HighPerformance"

-- Text rendering improvements
config.line_height = 1.0
config.cell_width = 1.0

-- Better rendering for transparent backgrounds
config.text_background_opacity = 1.0

for _, binding in ipairs(macos_text_nav) do
  table.insert(config.keys, binding)
end

return config
