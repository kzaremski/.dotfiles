# Omarchy Hyprland config: Lua, not .conf

**Critical:** this machine configures Hyprland in **Lua**, not the classic
`hyprland.conf` syntax. Any answer using `bind = SUPER, Q, killactive` or
`monitor = eDP-1,preferred,auto,1` is WRONG here. Do not suggest it.

Likewise `hyprctl keyword ...` does NOT work on this build. To drive Hyprland
from the shell, pass Lua to the dispatcher:

    hyprctl dispatch 'hl.dsp.focus({ workspace = "1" })'

## File layout

    ~/.config/hypr/
      hyprland.lua    # entry point; loads Omarchy defaults then the files below
      bindings.lua    # keybindings
      monitors.lua    # displays + workspace pinning
      input.lua       # keyboard/mouse/touch
      looknfeel.lua   # gaps, borders, animations
      autostart.lua   # startup apps

Omarchy's own defaults (read-only reference, never edit):
`/usr/share/omarchy/default/hypr/*.lua`

## Helper API (`o.*`, from default/hypr/helpers.lua)

    o.bind(keys, description, dispatcher, options)
    o.bind_toggle(keys, description, toggle, options)
    o.window(match, rules)          -- match as string = class
    o.launch(command)               -- wraps with "uwsm-app --"
    o.launch_on_start(command)
    o.launch_webapp(url) / o.launch_webapp_sole(name, url)
    o.launch_sole(match, command)
    o.exec_on_start(command)
    o.notify(message)
    o.shell_quote(v) / o.shell_succeeds(cmd) / o.cmd_present(cmd) / o.cmd_missing(cmd)

A string dispatcher is auto-wrapped in `hl.dsp.exec_cmd`.

## Core API (`hl.*`)

    hl.bind / hl.unbind
    hl.monitor{ output, mode, position, scale, transform }
    hl.workspace_rule{ workspace, monitor, persistent, default }
    hl.window_rule / hl.layer_rule
    hl.env(name, value)
    hl.animation{ leaf, enabled, speed, bezier, style }
    hl.curve / hl.config / hl.get_config
    hl.exec_cmd / hl.dispatch / hl.on / hl.timer
    hl.device / hl.gesture
    hl.get_active_window

## Dispatchers (`hl.dsp.*`)

    hl.dsp.focus{ workspace = "1" | "e+1" | "e-1" }
    hl.dsp.exec_cmd(cmd)
    hl.dsp.layout(...)
    hl.dsp.send_key_state(...)
    hl.dsp.window.close / .move / .resize / .drag / .swap
    hl.dsp.window.float / .fullscreen / .pseudo
    hl.dsp.window.bring_to_top / .cycle_next
    hl.dsp.workspace.move{ monitor = "l"|"r"|"u"|"d" }
    hl.dsp.workspace.toggle_special
    hl.dsp.group.toggle / .next / .prev / .active

## Examples (real, from this system)

    o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh host")
    o.bind("SUPER + B", "Browser", { launch = "chromium" })
    o.bind("SUPER + CTRL + U", "Symbols", "omarchy-menu summon trigger.symbols")
    hl.unbind("SUPER + F")        -- ALWAYS unbind before rebinding an existing key

    hl.monitor({ output = "eDP-1", mode = "preferred",
                 position = "auto", scale = 2, transform = 3 })

    hl.workspace_rule({ workspace = "1", monitor = "desc:Some Monitor SERIAL",
                        persistent = true, default = true })

    hl.animation({ leaf = "workspaces", enabled = true, speed = 5,
                   bezier = "easeOutQuint", style = "slide" })

## Monitor transform values

    0 = no rotation        4 = flipped
    1 = 90 deg             5 = flipped + 90
    2 = 180 deg            6 = flipped + 180
    3 = 270 deg            7 = flipped + 270

`transform = 3` is 270 degrees clockwise (equivalently 90 counter-clockwise).
That is the value this machine's built-in panel needs.

## TRAP: persistent workspace rules claim numbers even when the monitor is absent

`persistent = true` creates the workspace **even when the monitor its rule names
is not attached** -- known upstream behavior (hyprwm/Hyprland#11758, #9947;
Waybar hits it too, Alexays/Waybar#3110).

Consequence here: pinning 1-5 and 6-10 to the two dock monitors by `desc:` meant
that undocked, all ten numbers were claimed by monitors that did not exist. The
built-in panel had no workspace rule of its own, so Hyprland allocated it the
first unclaimed number and **every undocked boot landed on workspace 11.**

That is worse than cosmetic: `bindings/tiling.lua` only generates SUPER+1..0, so
anything above 10 has **no keybinding, no bar entry and nothing to scroll to** --
a window opened there is invisible and unreachable.

First fix (superseded): gate the pinning block on the dock's EDID (`VE248`), the
same way the panel rule is gated on `YHB03P24`, so that undocked the block is
skipped and 1-10 stay unclaimed.

**Removed outright on 2026-11-07.** Omarchy 4.5.0 ships this feature natively
and keys it on serial, which is what the hand-rolled version was reaching for.
`monitors.lua` now carries monitor geometry only, no workspace rules. See below.

## Per-monitor workspaces (Omarchy 4.5.0+)

`default/hypr/monitor-workspaces.lua`, new in `omarchy-settings 4.5.0-3`
(2026-11-04), gives every monitor its own workspaces 1-10, the way Niri gives
every output its own. Hyprland still numbers workspaces globally, so each
monitor owns a **block of ten**:

    SLOTS = 10
    workspace_id(monitor, slot) = block_of(monitor) * SLOTS + slot
    block_of_id(id)             = (id - 1) // SLOTS

Block 0 is 1-10, block 1 is 11-20, block 2 is 21-30. SUPER+3 goes to slot 3 of
the **focused monitor's** block, and the bar relabels every block as 1-10.

That is why `hyprctl` and the bar disagree, and it is not a bug: asking to move
a window to "workspace 1" on the monitor holding block 2 puts it on **21**.
Both numbers describe the same workspace.

Blocks are assigned by make/model/serial, never by connector or Hyprland
monitor id -- a dock renames its connectors between plugs, and Hyprland hands a
free id to whichever display turns up next. The assignment is persisted, one
line per monitor ever seen, tab-separated as block/connector/identity:

    ~/.local/state/omarchy/monitors/workspaces
    ~/.local/state/omarchy/monitors/workspaces-merged   # origin of guest workspaces

The bar reads the same file to learn which block is its own.

**Omarchy 4.6.0 moved these.** They were `monitor-workspaces` and
`monitor-workspaces-merged` directly under `omarchy/`; they now live in an
`omarchy/monitors/` directory alongside `settings` (the monitor panel's saved
scale/mode/rotation) and `scaling`.

TRAP, and it cost an afternoon: **the old paths are not deleted, they just stop
being written.** A bar widget still reading `monitor-workspaces` therefore sees
a frozen snapshot rather than an error, so it keeps drawing occupied
workspaces from Hyprland directly and silently loses only the active-workspace
indicator, whose slot comes from the block math that file feeds. Nothing logs.
If a cloned workspaces widget half-works after an Omarchy update, diff it
against `/usr/share/omarchy/shell/plugins/bar/widgets/Workspaces.qml` before
debugging anything else -- a clone is frozen at the version it was cloned from,
and only the parts upstream changed will break.

**Consequence worth knowing:** the built-in panel sorts first and claims block 0
permanently once recorded, whether or not it is attached. On this machine the
two dock monitors therefore sit at 11-20 and 21-30 and can never be 1-10 while
the panel's line exists. To renumber, delete the panel's line while docked --
`free_block()` takes the lowest free block -- and the panel takes the next one
when it returns. UNTESTED.

## The active workspace is a glyph, not a number (and reads as a blob)

Stock `omarchy.workspaces` draws the **focused** slot as a layout-mode glyph
instead of its number: a circle for `scrolling`, a triangle for `floating`, and
a solid rounded square for `dwindle`, which is the default. It is painted in
the same colour as every other label, so on dwindle the slot you are standing
on is a featureless filled blob -- you can see *that* one is active but not
*which number* it is.

The clone here keeps the number and inverts it instead: a pill filled with the
bar's foreground, the digit punched out in the bar's background. Clicking the
active slot still cycles the layout, so only the glyph is gone, not the
feature. `WidgetButton` has no background of its own -- its `active` property
only recolours the label -- so the pill is a `Rectangle` at `z: -1` behind the
label, and `foreground:` is overridden on the active slot with
`useActiveColor: false`.

TRAP: filling that `Rectangle` with `anchors.fill: parent` and
`radius: height / 2` gives a **circle**, not a pill. The slot is
`fixedWidth: Style.space(20)` by `fixedHeight: barSize`, which is very nearly
square, so half the height is also about half the width. Widening the slot
would cost roughly 60px of bar across all ten, so the pill is squashed
vertically instead -- `height: Math.min(parent.height - 6, parent.width * 0.64)`
-- which reads as a pill and costs no horizontal space at all.

Editing this file does NOT hot-reload. The plugin directory is a symlink into
`~/.dotfiles`, and the shell's QML watcher does not follow it; the save looks
like it worked and the bar keeps drawing the old shape. Run
`omarchy restart shell` and screenshot with `grim` to confirm, rather than
trusting the save.

There is no opt-out. `default/hypr/omarchy.lua:8` requires the module
unconditionally, and `default/hypr/bindings/tiling.lua` binds SUPER+1..0 to
`o.workspaces.focus(n)` and `o.workspaces.move_window(n)`. Restoring flat global
numbering would mean rebinding 1-10 in `bindings.lua` to dispatch ids directly,
which would then fight `reconcile()` on every monitor change. UNTESTED.

`M.reconcile()` runs on `hyprland.start`, `config.reloaded`, `monitor.added`
and `monitor.removed`. It re-homes each workspace onto the monitor whose block
owns it; a workspace whose monitor is unplugged joins the host monitor's block
after that monitor's own, and remembers its origin so it returns under its old
number when its monitor comes back. With all ten slots taken it stays a guest.

## Hard-won gotchas on this machine (Hyprland 0.56.2)

- **Never add a catch-all `hl.monitor({ output = "" })` rule.** On hotplug it is
  re-applied to already-connected monitors and clobbers the built-in panel's
  scale (drops it to 1) while leaving the rotation. Unmatched monitors fall back
  to Hyprland's defaults, which is what a catch-all would have given anyway.
- **`persistent = true` workspace rules still create the workspace when the named
  monitor is absent** -- Hyprland falls it back onto whatever output exists. It
  does NOT skip the rule. Undocked this yields ten workspaces on the panel.
- The built-in GPD Pocket 4 panel is natively portrait and needs `transform = 3`
  on BOTH the monitor rule and the touchscreen device rule.
- Validate every config change with `hyprctl reload` then `hyprctl configerrors`.

## Cursor moves but clicks do nothing

TWO different faults share this symptom. They need different answers, and the
fix for one does NOT work on the other.

### 1. Replugged pointer never gets focus

Triggered by unplugging and replugging a mouse, including moving it between
ports on the dock.

Hyprland adds the device and renders its motion, but the seat never assigns
pointer FOCUS for it. Motion updates the cursor regardless of focus; button
events need a focused surface, so they go nowhere.

Cleared by one pointer event from any other device, or:

    omarchy-unstick-mouse            # SUPER+CTRL+M

### 2. XWayland app leaves clicks dead -- hyprwm/Hyprland#8146

NOT games specifically. Seen with Project Zomboid, Prey, TF2 **and DaVinci
Resolve**. The common factor is an XWayland app, not gaming. Games trigger it
more because of the sheer rate of input, not because they are games -- Resolve
took one odd interaction to do the same thing.

Clicks die everywhere afterward, not just in the app.

What the fault actually looks like, which is more specific than "no clicks":

    already-active mouse   moves the cursor, no clicks
    NEWLY plugged mouse    nothing at all -- no motion, no clicks
    trackpad (pre-existing) moves, clicks, AND fixes everything

So it is not "any pointer event clears it". A wedged seat will not accept NEW
pointer devices at all; what clears it is switching to a DIFFERENT,
ALREADY-REGISTERED device. Confirmed by plugging a second external mouse while
wedged: Hyprland listed it in `hyprctl devices` and it was completely inert,
while the original mouse still moved the cursor.

**omarchy-unstick-mouse CANNOT fix this**, and SUPER+CTRL+M will not help. It
works by creating a new virtual uinput pointer, which is exactly the class of
device a wedged seat ignores. The tool remains valid for fault 1 above.

Everything tried against a live fault that did NOT work:

  * omarchy-unstick-mouse / SUPER+CTRL+M (new device -- ignored)
  * a focus change (`hl.dsp.focus`)
  * a compositor-side cursor warp (`hl.dsp.cursor.move`)
  * moving the window between monitors (the workaround #8146 itself reports)
  * **software cursors** -- `cursor:no_hardware_cursors = true` was applied,
    the machine rebooted with it active, and the fault still occurred. The
    hardware cursor plane is NOT the cause here, whatever #8146 says.

The ONLY thing confirmed to clear it: **open the lid and move the built-in
trackpad.** Works every time.

### Do not chase these as hardware

Every obvious check comes back CLEAN in both cases:

    hyprctl devices          # the mouse IS listed
    hyprctl cursorpos        # returns sane, changing coordinates
    lsusb                    # device present
    hyprctl layers           # nothing but background + bar

Also not the cause, all checked: a stuck XWayland grab (killing Xwayland is
not even possible -- it is a Hyprland child and ignores SIGTERM), leftover
game processes, fcitx5, mixed DPI, and the dock.


### Changing display scale kills the workspace active indicator (2026-12-11)

Symptom: the workspace numbers render normally, occupied ones stay bright, and
the active-workspace pill is simply absent. Looks exactly like an Omarchy
update broke the clone -- it is not.

`shown` needs `root.monitor`, which stock resolves as:

    return screen ? Hyprland.monitorFor(screen) : Hyprland.focusedMonitor

The `focusedMonitor` fallback only fires when `screen` is *null*. When the
outputs are destroyed and recreated, every Wayland client is left holding a
**dangling** screen object, which is non-null.
`monitorFor()` returns null for it, and the expression yields null with no
fallback. A null `root.monitor` makes `shown` false for every slot, so the pill
disappears. The numbers survive because `occupied` reads `Hyprland.workspaces`
directly and never touches the monitor.

The proven trigger is **changing the internal monitor's scale from the Omarchy
menu**, which makes Hyprland tear the output down and build it again. On
2026-12-11 the toggle file was written at 14:00:21.162 and the output churn
followed at 14:00:21.5xx, in that order, in the same second:

    ls --full-time ~/.local/state/omarchy/toggles/hypr/internal-monitor-scale

A real blank, a dock event or the lid should do the same thing in principle,
but only the scale toggle has actually been observed doing it here -- and it is
a reliable on-demand reproducer, which is the useful part.

Confirm it in the shell log rather than guessing -- all of these land in the
same second, and the timestamp is the point: compare it against when Omarchy
actually updated before blaming the update.

    journalctl --user -b | grep -E "no outputs - creating placeholder"
    journalctl --user -b | grep -E "dangling screen object|does not correspond to a real screen"

`omarchy restart shell` always fixes it, because it rebuilds the bar windows
against live screens. The durable fix is to fall back whenever the LOOKUP
fails, not only when the screen is missing (CLONE DIVERGENCE 4 in
Workspaces.qml) -- that also makes the binding depend on `focusedMonitor`, so
it re-evaluates and recovers on its own.

Stock omarchy.workspaces has the identical binding and breaks the same way, so
this is not something the clone introduced.
