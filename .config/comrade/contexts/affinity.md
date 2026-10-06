# Affinity v3 on native Wine

## What is installed, and where the installer came from

Affinity v3 (the unified `Affinity.exe` -- not the separate v2 Photo/Designer/
Publisher) runs on **native Wine**, not CrossOver.

The installer is **"Install Affinity for Enterprise (Intel/AMD)"** from
Affinity's own download page -- the enterprise/offline installer, not the
small web bootstrapper. It landed as `~/Downloads/Affinity x64.exe`, 643 MB,
and installs without needing network access mid-install. Version 3.3.0.4850.
If this ever needs redoing, get that same enterprise build: the consumer
bootstrapper pulls WebView2 and the Canva sign-in flow during install, which
is the part that is flaky under Wine.

    prefix        ~/.affinity                       (win64)
    app           ~/.affinity/drive_c/Program Files/Affinity/Affinity/Affinity.exe
    patched wine  ~/.local/share/wine-affinity/wine-11.17-amd64
    launcher      ~/.local/bin/affinity
    menu entry    ~/.local/share/applications/affinity.desktop
    stock DLLs    ~/.affinity/stock-dlls/

System `/usr/bin/wine` (Arch package, 11.17) is deliberately **untouched**.
Launching with it is the instant revert: same prefix, same install, no
cleanup -- it only reintroduces the overlay bug below.

## Build recipe

Per the [AffinityOnLinux Wine guide](https://github.com/seapear/AffinityOnLinux/blob/main/Guides/Wine/Guide.md):

    pacman -S --needed wine winetricks curl
    export WINEPREFIX="$HOME/.affinity"
    wineboot --init
    winetricks --unattended --force remove_mono vcrun2022 dotnet48 corefonts win11
    wine "$HOME/Downloads/Affinity x64.exe"

`remove_mono` matters: Affinity needs **real** .NET Framework 4.8, and
wine-mono will shadow it. Verify afterwards that
`NET Framework Setup\NDP\v4\Full\Release` is >= 528040 (ours reads 528049) and
that `drive_c/windows/mono` is gone.

Wine 11+ needs **no** WinRT shim. The `Windows.winmd` + `wintypes.dll` steps in
every guide are for Wine 10.x only -- skip them, and do not set a `wintypes`
override.

## The path-overlay mismatch -- the real bug, solved 2026-10-03

For weeks the complaint was "bezier curves render mismatched": the blue
node/path overlay did not sit on the filled shape.

**The fill was always correct. The overlay was the liar.** This was established
by exporting -- the PNG and the SVG both matched the fill, not the overlay --
and it is the opposite of the obvious reading, so it cost most of a day.

Why it looked intermittent: a single quadratic approximates a *short, nearly
flat* cubic almost exactly. Text converted to curves is made of exactly those,
so it looked perfect. Drag a node and create a long, strongly curved segment
and the error becomes obvious. Same bug throughout.

Cause: Wine's `d2d1` stores **one** control point per vertex
(`d2d_figure.bezier_controls`) -- quadratics only -- so `AddBezier` lossily
converts each cubic into a **single** quadratic. Affinity draws its overlay
through Direct2D, confirmed with `WINEDEBUG=+d2d`: **14288**
`d2d_geometry_sink_AddBezier` calls during one editing session.

Fix: `d2d1.dll` from [Arecsu/wine-affinity v1.2](https://github.com/Arecsu/wine-affinity/releases)
(patch 0008 -- adaptive quadratic subdivision, after noahc3/WineFix), copied
over the one in the user-local Wine build's `lib/wine/x86_64-windows/`.

Not tried yet from that same archive: `opencl.dll` and `dxcore.dll`. The OpenCL
patch is device-name substring matching, which is plausibly why the 890M is
rejected (below). Install one at a time and verify by inode.

## How Wine resolves builtin DLLs -- read this before swapping any DLL

Wine loads a builtin **only** from `<wine>/lib/wine/x86_64-windows/`. It does
**not** use the prefix's `drive_c/windows/system32/` copy (which exists, is
the same size, and is a decoy), and `WINEDLLPATH` does not override it either.
Both were tried; both did nothing.

Because the Arch package's copy is root-owned, patching system Wine needs root
and gets silently reverted by `pacman -Syu`. The clean answer is a **user-local
Wine build** -- [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds)
publishes matching versions, and its lib dir is writable. Taking the build that
matches the system Wine version means the existing prefix and install carry
over with no reinstall.

Two traps:

* **The `+loaddll` trace lies.** It prints `C:\windows\system32\d2d1.dll` while
  actually mapping the file out of the Wine lib dir. The only trustworthy check
  is the **inode** in `/proc/<pid>/maps` against `stat -c%i` of each candidate.
* **Do not compare address spans.** d2d1 has an outlier mapping ~5 MB above its
  base, so span looks like 5.3 MB even for the stock DLL. Sum the mapping sizes
  instead: stock ~0.54 MB, patched ~5.17 MB.

Never set a `native` DllOverride for these files. They carry the `Wine builtin
DLL` marker, so `native` makes the loader reject them outright and the app dies
with `0xC06D007E` (the MSVC delay-load `ERROR_MOD_NOT_FOUND` helper exception).
Leave the override unset; builtin is the default and is correct.

Version match matters. This 11.5-built DLL is fine on 11.17, but under
CrossOver's wine-10 fork it loaded and then crashed at D3D device creation.

## Affinity cannot read back its own Window.xml

On exit Affinity writes `Settings/Window.xml` containing empty `<Dialogs />`
and `<Windows />`. Reading those back null-derefs in
`Serif.Affinity.Settings.WindowSettings`, so the **next** launch dies in
`Application.InitialiseServices` before any UI appears. It is self-inflicting:
clearing `Settings/` buys exactly one good launch, and launch #2 dies again.

Found by binary search over all 34 settings XMLs (12 test launches).
`Window.xml` **alone** reproduces it; the other 33 together launch fine.
Deleting just that one file before launch avoids it, at the cost of not
restoring window/dialog positions.

Fast diagnostic, no debugger: **`Log.txt` line count**. 10 lines = settings
crash (it stops right after printing the data paths); 17+ = got past settings.
The crash attachment log is exactly 1030 bytes.

[noahc3's AffinityPluginLoader + WineFix](https://github.com/noahc3/AffinityPluginLoader/)
fixes this properly via Harmony patching, and is the recommended long-term
answer. It currently **disables Canva sign-in**, so install it only after the
install is activated. Not installed as of 2026-10-03.

## Known-noisy log lines that are NOT faults

`[DXCore] Error 0x80004002 Failed to create adapter factory!` (E_NOINTERFACE,
DXCore unimplemented), `ColourProfileManager.cpp ... WcsEnumColorProfilesSize
error 120 - Call not implemented` (Windows Color System stubs), `Wintab: Initial
WTInfo call failed` (no tablet), `err:combase:RoGetActivationFactory ...
AsyncCausalityTracer`, `err:ole:CoGetContextToken apartment not initialised`.

## Open

* **OpenCL is refused**: `[OpenCL] Found 1 devices ... AMD Radeon 890M
  Graphics, Version: OpenCL 2.0 ... (Skipping unsupported device)`. So GPU
  compute is off regardless of the in-app setting. The patched `opencl.dll`
  from the v1.2 archive is the next thing to try.
* `UseHardwareAcceleration2` in `PerformancePreferences.xml` does **not**
  disable the D3D canvas renderer -- a D3D device is still created with it set
  to `False`. It appears to govern OpenCL compute only, so it is useless as a
  software-rendering switch.

## History

CrossOver 25 (user-local `~/cxoffice`, bottle `MainBottle`) ran Affinity until
2026-10-03 and was then uninstalled completely -- its wine-10.x fork was too
old for the patched DLLs, and CodeWeavers only publishes sources for their
current release (26.3.0), so building a matching d2d1 was not possible either.
Uninstalled with `cxuninstall --force`, bottles wiped, ~5.9 GB reclaimed. The
bottle was verified empty of user documents first.
