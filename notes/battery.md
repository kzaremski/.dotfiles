# Battery health, wear and cycle tracking

GPD Pocket 4, GFL NB0373-465272, 44.984 Wh design. Written 2026-12-04.

## What the firmware does and does not report

**Health: readable. Cycle count: never populated.**

    energy_full / energy_full_design   40.433 / 44.984 Wh  = 89.88%
    upower -i ...                      capacity: 89.8831%
    cycle_count                         0          <- not "new", MISSING
    upower charge-cycles                N/A

`cycle_count` reading a literal `0` is the trap: it looks like a pristine
battery rather than absent data. Cross-check `upower`, which honestly prints
`charge-cycles: N/A`. The field is empty at the ACPI level, so **no Linux-side
tool can recover it** -- the data never reaches the OS. Don't go hunting for a
driver or a module for this; there is nothing to read.

There is also **no charge-threshold control** on this firmware: no
`charge_control_start/end_threshold`, no `charge_behaviour` anywhere in
/sys. So the single most effective wear mitigation -- capping charge at
~80% -- is not available from Linux. Worth checking the BIOS (Fn+Del at
boot) for a battery-care option; nothing in the OS can do it.

## Why 89.9% at ten weeks old is the interesting number

OS installed **2026-09-21** (first pacman log entry), so as of 2026-12-04 the
machine is ~74 days old. It has lost **4.551 Wh, about 10% of design, in ten
weeks**.

Estimated throughput over the logged window is **~0.63 equivalent full cycles
per 6.5 days**, i.e. roughly 3/month, so call it ~7 equivalent cycles since
install. Li-ion does not lose 10% in 7 cycles -- cycle wear over that many
cycles is a fraction of a percent. **So this is not cycling wear.** What is
left is calendar and state-of-charge aging, accelerated by heat: a cell held
near 100% on AC, next to an APU that was running the `performance` profile
with the fan at its EC floor.

Two honest caveats before treating 89.88% as gospel:

- `energy_full` is the firmware's **own estimate**, and it recalibrates. A
  pack that has not seen a full discharge-to-charge sweep can report a
  pessimistic value. Some of that 10% may be calibration, not wear. A couple
  of deeper cycles would firm the number up.
- The install date is not the cell's manufacture date. It may have sat in a
  warehouse at an unknown charge and temperature first.

Mitigations, in order of effect:
1. Don't leave it parked at 100% on AC. This is the big one and the only one
   fully under your control today.
2. Keep it cool -- see [thermals.md](thermals.md). The fan/TDP work that
   quietened `power-saver` also drops the pack temperature, which matters
   for calendar aging as much as for noise.
3. BIOS charge limit, if one exists on 2.07/2.11.

## The tooling, and why there are two tools

[battery-report](../.local/bin/battery-report) answers *how have I been using
it lately* from UPower's own D-Bus history. That history is only about a week
deep (measured: 6.5 d, oldest sample 2026-11-27) and, critically, **UPower
never stores `energy_full`** -- only charge percentage and rate. So it cannot
show degradation at all, at any span.

Hence a second, persistent series:

    battery-track     one TSV line per run; world-readable sysfs only, no root
    battery-health    reads that log: health trend, estimated cycles
    battery-health --graph [soc|health|both] [--days N]
                      terminal chart of the same log

    ~/.local/share/battery-history/samples.tsv

Driven by a **user** timer, not a system one -- it needs no privileges:

    systemctl --user enable --now battery-track.timer
    systemctl --user list-timers battery-track.timer

Every 10 min, `Persistent=true` so a suspend or powered-off stretch still
gets a sample on each side and the discharge across the gap is accounted
for once.

**The log is never pruned, on purpose.** Old samples are the whole point: a
two-year-old capacity reading is what makes the trend real, and UPower's
~6.5-day window is exactly the limitation this exists to escape. Do not add
age-based rotation. The cost is trivial -- 100 bytes a sample measured, so
~440 KB a month, ~5.3 MB a year -- and it is plain TSV, which compresses to
roughly a tenth. Do not downsample the long 100%-parked plateaus either:
their length is the calendar-aging signal. If the file ever genuinely needs
bounding, fold samples older than a year into one daily min/max/mean row
(~1,100 rows a year) rather than deleting any span.

### The --graph renderer

Columns are drawn with the Unicode eighth-blocks (U+2581..U+2588): 8 sub-rows
of vertical resolution inside one character cell. Three choices in there are
deliberate and easy to "fix" wrongly later:

- **Buckets are even in time, not in sample count.** Sampling has gaps
  (suspend, poweroff). Bucketing by index would compress a six-hour hole into
  a continuous-looking line.
- **Gaps are marked on the axis, not in the plot.** A dot replaces the axis
  rule under any bucket with no sample. Drawn inside the plot they read as
  data sitting at zero.
- **An autoscaled panel drops its floor 15% below the minimum.** Otherwise
  columns *at* the minimum render as zero height, which is visually identical
  to missing data. Charge level is the exception: it is pinned to 0-100
  because that is its semantic range, so a full battery reads as full rather
  than as a peak.

Charge level is the panel worth looking at -- it shows how long the pack sits
parked at 100%, which is the calendar-aging driver. The health panel will stay
near-flat for weeks; its visible steps are the firmware re-estimating.

### Reading the cycle estimate correctly

Cycles are **integrated, not measured**: sum every drop in `energy_now`,
divide by design capacity. Two limits, both printed in the output so they
cannot be forgotten:

- It is a **lower bound**. A discharge and recharge that both fall between
  two samples nets out and is invisible.
- It covers **only the logged period**, never the battery's life before
  logging began. There is no way to recover the earlier total.

`battery-health --seed` backfills from UPower's ~1 week of charge history so
the series does not start empty. Those rows are marked `src=upower` and are
derived (charge % scaled by the *current* `energy_full`), never direct
readings; `src=sysfs` rows are measured. Health drift across one week is far
below the sampling error, so scaling by today's `energy_full` is safe for
that span and wrong for a longer one.

`energy_full` moves in coarse steps, so expect **weeks** before a slope is
meaningful. `battery-health` refuses to print a rate under a 14-day span
rather than extrapolate from quantisation noise.

## Related

[thermals.md](thermals.md) -- heat is the other half of calendar aging.
[machine.md](machine.md) -- hardware baseline.
