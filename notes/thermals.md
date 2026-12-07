# Fan, TDP and thermals

GPD Pocket 4 (G1628-04), Ryzen AI 9 HX 370. Measured 2026-12-04, BIOS 2.07.
All fan figures below were taken with the EC in **silent mode** (the orange
Fn+= indicator), i.e. against the firmware's *quietest* setting.

## The fan is driven by the EC, and silent mode still floors it at ~1950 rpm

`Fn+=` cycles fan modes entirely inside the embedded controller. The keypress
never reaches Linux: watching `pwm1_enable` across repeated presses shows no
change at all. So the key and any userspace control are alternatives, not
layers -- taking manual control overrides whichever mode the key selected.

Idle in silent mode sits at **1950-2550 rpm at 38-48 C**, and that floor is
independent of the power profile. Measured across all three profiles with the
machine idle:

    performance   platform_profile=performance  gov=performance  ~1950 rpm
    balanced      platform_profile=balanced     gov=powersave    ~1950 rpm
    power-saver   platform_profile=low-power    gov=powersave    ~1950 rpm

Tctl moved only 40.5 -> 36.9 C across that sweep. **Power profiles do not
affect fan noise on this machine.** Do not go looking there again.

Above ~41 C the EC curve does track temperature, and it decays slowly
(still 2328 rpm at 46 C three minutes after load ended):

    41 C idle -> 1958    57 C -> 2186    65 C -> 3194    74 C -> 3796

The EC is **not** driving off Tctl. Observed rpm climbing 2055 -> 2379 while
Tctl held flat at 43.0 -> 43.1 C, so it uses its own sensor (skin, VRM or
SSD). Keeping the CPU cool is therefore not a way to nudge the EC curve.

## Driver: gpd_fan, already in-tree

`gpd_fan` ships in `linux-omarchy` (confirmed 7.2.15) -- nothing to install,
no DKMS. It appears as hwmon with `name` = `gpdfan`; **the hwmon index is not
stable across boots, always resolve by name**.

    pwm1_enable   0 = full speed, 1 = manual, 2 = EC decides
    pwm1          0-255, only writable in mode 1; reads EOPNOTSUPP in mode 2
    fan1_input    rpm, read-only

Entering manual mode sets pwm to 255 first as a deliberate safety default, so
it gets loud for a moment before your value lands.

Measured pwm -> rpm on this unit. **No stall point: it runs cleanly to zero**,
so no kick-start logic is needed.

    0->0    10->160   20->473   30->799   40->1077  50->1380  60->1640
    70->1942  80->2182  90->2461  100->2678  120->3185  140->3630  255->5940

Anything under pwm 70 is already quieter than the firmware's quietest.

## At idle the fan is almost pure noise

Idle package draw is **1.5 W** (RAPL, `/sys/class/powercap/intel-rapl:0`,
root-only). Across the whole pwm sweep from 5940 rpm down to **0 rpm**, Tctl
moved 45.1 -> 44.1 C. Passive cooling holds ~44-48 C with the fan stopped, and
temperature was still *falling* with no airflow at all.

Caveat: measured in a cold room (furnace off). Expect idle to rise with
ambient; the curve's first step is 60 C, leaving ~12 C of headroom before the
fan starts at idle. Re-measure in summer.

## TDP: 28 W PPT, and capping frequency above 2 GHz is counterproductive

All-core load, each cap held to equilibrium-ish, EC silent fan:

    cap MHz   watts   Tctl    rpm
    5157       28.0   70.9    3704     unrestricted
    3000       28.0   75.2    3892     <- WORSE: same watts, hotter, louder
    2400       28.0   75.1    3913     <- WORSE, same reason
    2000       24.3   71.5    3878
    1600       17.4   63.4    3450
    1200       13.6   58.1    3115

The part is **PPT-limited at a flat 28 W**, matching the Pocket 4's "28 W
class" in the kernel DPTCi RFC. Above ~2 GHz a cap just redistributes the same
28 W into more cores at a worse voltage point, so it runs hotter *and* louder
for nothing. Useful caps are 1600 and 1200 only.

With the fan pinned low instead of EC-controlled, 90 s all-core (none had
reached equilibrium; trend extrapolated from the last interval):

    1200 MHz + pwm 20 (465 rpm)   69.5 C at 90 s, +2.0 C/15 s  -> high 70s
    1200 MHz + pwm 40 (1046 rpm)  71.4 C at 90 s, +1.3 C/15 s  -> mid/high 70s
    1600 MHz + pwm 40 (1066 rpm)  81.8 C at 90 s, +1.8 C/15 s  -> upper 80s

**1200 MHz is the ceiling for a quiet profile.** At 1600 the die trends past
the 85 C panic threshold, so the daemon would keep handing the fan back to the
EC under load and you would get the loud fan anyway.

Note how little the fan matters at this wattage: pwm 40 started 6.3 C hotter
than pwm 20 yet finished only 1.9 C hotter.

### What does not work for TDP

- **Kernel-native (the eventual right answer):** the AMD DPTCi driver RFC
  (March 2026) DMI-matches "GPD Pocket 4" and exposes limits through the
  `firmware-attributes` sysfs ABI. Not merged. Confirmed absent here: no
  `dptc` module, no `/sys/class/firmware-attributes`.
- **ryzenadj** (AUR 0.19.0): Strix Point is family 0x1A and support is
  partial -- writes reportedly land via PCI config but `--dump-table`
  monitoring fails, and curve-optimizer/undervolt is broken on this family.
  Unnecessary anyway: a frequency cap gets the same thermal result through
  the kernel. Don't reach for it without a reason.

## Omarchy has no fan control

Grepped the whole tree: zero fan, pwm or thermal code (the `fan` hits are the
Irish and Catalan translations, where it is an ordinary word). There is also no
power-profile hook -- `omarchy-powerprofiles-set` never calls `omarchy hook`,
and the hook types are only battery-low, font-set, post-boot, post-update,
pre-refresh-pacman, theme-set.

`omarchy powerprofiles` is a wrapper over power-profiles-daemon that remembers
a profile per AC/battery state in `~/.local/state/omarchy/powerprofiles/` and
replays it at login from `autostart.lua`. It only writes that state when a
profile is named explicitly, so `autodetect` never clobbers a saved choice.
Default with nothing saved is performance on AC, balanced on battery.

Quirk worth knowing: in the performance profile,
`energy_performance_available_preferences` collapses to the single value
`performance`. The full list returns only once the governor is `powersave`.
That is the governor locking EPP, not a broken driver.

## gpd-fanprofile

Hence `/usr/local/bin/gpd-fanprofile` (this repo, `root/`). It follows PPD's
`ActiveProfile` over D-Bus, so the bar widget's power menu drives it too, not
just the CLI. One profile is managed (default `power-saver`); every other
profile gets `pwm1_enable=2` and the cap cleared, returning the fan to
whichever EC mode `Fn+=` last selected.

    performance / balanced  ->  EC control, no cap
    power-saver             ->  freq cap + manual pwm from a k10temp curve

Config in `/etc/gpd-fanprofile.conf`; restart the unit after editing (no
config reload). Fails safe: `ExecStopPost`, an EXIT/INT/TERM trap and a
temperature panic all hand the fan back to the EC.

Three implementation traps, all hit while building it:

- `echo x > /sys/...` **cannot** be silenced with `2>/dev/null` -- the failure
  comes from the shell performing the redirection, not from echo. Wrap it:
  `{ echo x > /sys/...; } 2>/dev/null`.
- Hysteresis state must not be updated inside `$(...)`. Command substitution
  runs in a subshell, so the assignment is discarded and the hysteresis
  silently does nothing. Measured effect: the fan flapped 1050<->1771 rpm
  every 3 s at the 78 C boundary. The function sets a global instead.
- A `trap cleanup TERM` whose handler does not `exit` does **not** stop the
  daemon. Bash runs the handler once the foreground `sleep` returns and then
  *resumes the while loop*, so systemd waits out `TimeoutStopSec` (90 s) and
  SIGKILLs it: `State 'stop-sigterm' timed out. Killing.` Worse, the resumed
  loop retakes manual PWM after cleanup already released it, so the kill
  leaves the fan latched in mode 1 with nothing supervising it -- only
  `ExecStopPost` saved it. INT/TERM must exit explicitly, and `cleanup` must
  then be idempotent because the EXIT trap fires it a second time on the way
  out. Verified: SIGTERM now exits in ~2 s with one release, down from 90 s
  and a SIGKILL.

### The unit died silently to a systemd ordering cycle (2026-12-07)

Symptom: on `power-saver` the fan ran the EC curve anyway, `pwm1_enable` stuck
at 2, and `systemctl status` said `enabled` with **no failure** -- just
`inactive (dead)`. Nothing in the service's own journal, because it never ran.

`power-profiles-daemon` 0.30-10 (2026-12-04) is ordered `After=multi-user.target`
and is `WantedBy=graphical.target`. This unit was `WantedBy=multi-user.target`
*and* `After=power-profiles-daemon.service`, which closes a loop:

    gpd-fanprofile -After-> ppd -After-> multi-user.target -After-> gpd-fanprofile

systemd breaks a cycle by **deleting a job**, and it picked ours:

    multi-user.target: Found ordering cycle: gpd-fanprofile.service/start
      after power-profiles-daemon.service/start after multi-user.target/start
      - after gpd-fanprofile.service
    multi-user.target: Job gpd-fanprofile.service/start deleted to break
      ordering cycle starting with multi-user.target/start

The running instance was not affected, so it kept working for the 22 h until
the next reboot -- the break and the cause are a reboot apart, which is what
made it look unrelated to the ppd update.

Fix: `WantedBy=graphical.target`, following ppd rather than racing it. Grep
`journalctl -b | grep 'ordering cycle'` when an enabled unit is inexplicably
dead; it is logged against the *target*, never the service, so
`journalctl -u <service>` shows nothing at all.

Without curve hysteresis the fan audibly cycles whenever sustained load parks
the die on a step boundary, which is more irritating than a constant speed.
`CURVE_HYST` degrees must pass before it steps back down.

## Battery

Heat is half of calendar aging, so the two topics are linked: the pack has
lost ~10% of design capacity in ten weeks on roughly 7 equivalent cycles,
which is not cycling wear. Full write-up, tooling and the measured figures
are in [battery.md](battery.md).

## Related

[machine.md](machine.md) -- hardware baseline.
[battery.md](battery.md) -- health, wear and cycle tracking.
[storage.md](storage.md) -- the I/O stalls, which are a separate fault.
