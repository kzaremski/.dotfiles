# Storage, I/O stalls, and SSD wear

btrfs on an encrypted NVMe, with the write-amplification behavior that makes
this machine periodically stall. Written 2026-11-23.

## Layout

    /            btrfs, subvol=@, on /dev/mapper/root (LUKS)
    mount opts   compress=zstd:3, ssd, space_cache=v2, commit=30 (default)
    swap         /swap/swapfile  23.1G  priority 0
                 /dev/zram0      23.1G  priority 100   <- fills first, lives in RAM
    resume       resume=/dev/mapper/root resume_offset=... (hibernate works)

zram having the higher priority is deliberate but has a consequence: its pages
are compressed **in RAM**, so they count against the hibernate image size. See
the hibernate notes before blaming hibernate failures on anything else.

## THE SYMPTOM: cursor moves, nothing responds, then it all arrives at once

If the machine appears frozen but **the mouse cursor still moves**, and when it
recovers every queued click and keystroke replays in a burst, that is **not a
freeze**. It is an I/O stall. The kernel is alive; the cursor is drawn on a path
that needs no disk, while everything else blocks waiting on the SSD. Input is
queued in the compositor, not lost -- which is exactly why it replays.

A true freeze loses input. A stall replays it. That one observation tells the
two apart before you look at anything.

### Measuring it

The kernel counts stall time directly. `total` is microseconds since boot:

    cat /proc/pressure/io      # also cpu, memory

    some = at least one task stalled
    full = EVERY runnable task stalled   <- this is the one that is "the freeze"

Measured on 2026-11-23 after 34 h uptime:

    io full total = 2,340,020,797 us  = 39 minutes of total stall
    io some total = 2,969,406,198 us  = 49 minutes with something blocked
    memory full   =   153,297,166 us  = 153 s   <- NOT a RAM problem
    cpu full      =             0     <- NOT CPU starvation

Compare `memory` and `cpu` before concluding. Here they ruled themselves out.

### Finding the writer

    # per-process bytes actually sent to the block layer, this boot
    for p in /proc/[0-9]*; do
      awk '/^write_bytes/{print $2, "'"$(cat $p/comm 2>/dev/null)"'"}' $p/io 2>/dev/null
    done | sort -rn | head

    # what reached the device
    awk '$3=="nvme0n1"{printf "%.1f GB written\n", $10*512/1e9}' /proc/diskstats

## Write amplification is the root cause

Measured over one 34 h period: **1,493 GB written to the device**, against a
state directory holding only **746 MB** of final data. Roughly 2000x.

The mechanism is btrfs copy-on-write plus `compress=zstd:3`. Appending to a file
does not append in place -- it rewrites extents, recompresses them, and the
transaction commit (every 30 s by default) flushes the lot. Anything that writes
a log or journal continuously pays this multiplier. Long-running agent sessions
writing JSONL transcripts are the worst case seen here.

Consequences:
- Bursts saturate the device, the commit blocks all writers, `io full` spikes,
  the desktop stalls for up to a minute.
- Lifetime read:write ratio on this machine is **1:3** -- three bytes written
  for every one read, which is backwards for a desktop and is this effect
  visible at the device level.

Mitigation for append-heavy trees: `chattr +C` (NoCoW) on a **new** directory,
then move the contents in -- `+C` only affects files created afterwards. It
disables compression and checksums for those files, which is a real tradeoff and
fine for logs, wrong for anything you need integrity on.

Raising `commit=` above 30 s does **not** help. It batches more dirty data into
each commit, making individual stalls longer.

## The indexer multiplies it

`localsearch` (package `localsearch`, formerly Tracker 3) indexes `$HOME`
recursively. It is a hard dependency of **nautilus** and nothing else, so its
entire payoff is content search in the Files window.

Default exclusions are thin: it skips a directory containing `.git`, `.hg`,
`.nomedia` or `.trackerignore`, which spares real repos but **not** build output
or caches. Observed indexing 96,190 files in a cargo target dir and 113,978 in
`~/.cache`, and writing 14.4 GB in one boot -- landing precisely during builds,
when the system is already saturated.

Fix without losing the feature: drop a `.trackerignore` file into build and
cache trees. No root, instantly reversible.

    localsearch status          # files indexed, failures, idle/busy
    gsettings get org.freedesktop.Tracker3.Miner.Files index-recursive-directories

## SSD wear baseline

Drive: KIOXIA EXCERIA PLUS G3, 2 TB. Kioxia rates this model **1200 TBW** over
a 5-year warranty. Needs `smartmontools`:

    sudo smartctl -a /dev/nvme0n1

Baseline recorded **2026-11-23** so later drift is measurable:

    Percentage Used                 1%
    Available Spare                 100%  (threshold 5%)
    Data Units Written              9.98 TB
    Data Units Read                 3.25 TB
    Power On Hours                  605
    Power Cycles                    1354
    Unsafe Shutdowns                21
    Media and Data Integrity Errors 0
    Error Information Log Entries   0

Read from that:
- 9.98 TB / 605 h = **16.5 GB/hour** lifetime average. A single heavy day hit
  43.1 GB/h, i.e. 2.6x normal, and accounted for 15% of every byte the drive had
  ever written in 5.7% of its powered-on life.
- At the lifetime rate the 1200 TBW limit is ~20 calendar years away; even if
  every day were as heavy as that one it is ~8 years. The warranty expires
  first. Endurance is not a concern on this machine; **performance** is.
- `Percentage Used: 1%` cannot distinguish a 1200 TBW rating from 800 TBW --
  0.83% and 1.25% both round to 1%. It will separate them near 8 TB written.
- **Power Cycles 1354 in 605 h is one every 27 minutes**, far more than this
  machine is actually rebooted. Most likely the NVMe entering a deep low-power
  state on idle or during s2idle, each counted as a cycle.
- **Unsafe Shutdowns 21** is the hardware's own record of forced power-offs.
  The journal only retains the last few boots, so SMART is the better source for
  "has this machine been hard-powered-off, and how often".

## Related

[llm.md](llm.md), [transcription.md](transcription.md) -- other heavy writers.
