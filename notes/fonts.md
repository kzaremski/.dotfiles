# Fonts: one collection, every app

## Layout

    ~/Nextcloud/Fonts              the collection, synced -- source of truth
    ~/.config/fontconfig/fonts.conf  adds that dir to fontconfig
    ~/.local/bin/install-fonts     add fonts + refresh, and say what to restart

384 font files in 19 per-family folders as of 2026-10-03, giving 175 families.
Licence and readme files live alongside them; fontconfig ignores non-fonts, and
it scans **recursively**, so the per-family subfolders need no flattening.

`~/.local/share/fonts` is deliberately **empty and unused**. Keeping one
directory means a font saved on any machine syncs everywhere, instead of
existing in two places that drift.

## The config

    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <dir>~/Nextcloud/Fonts</dir>
    </fontconfig>

fontconfig expands `~` itself, so this stays portable across machines.

## Everything reads fontconfig -- including Wine

This is the part that contradicts most guides. The usual advice is to copy or
symlink fonts into `$WINEPREFIX/drive_c/windows/Fonts`. **That is unnecessary
here.** Wine enumerates fontconfig and registers each font from its Unix path:

    HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts
      Archivo Black (TrueType)  REG_SZ  Z:\home\kzaremski\Nextcloud\Fonts\Archivo\static\Archivo-Black.ttf

Verified 2026-10-03: Wine registered 1261 fonts, **321 of them from
`~/Nextcloud/Fonts`**, with nothing copied into the prefix. The prefix's own
Fonts dir holds only the 31 `corefonts` files winetricks installed.

## Adding fonts

    install-fonts path/to/Font.ttf          # copies into the collection
    install-fonts path/to/FontFamilyDir/    # copies the folder's fonts
    install-fonts                           # refresh only, after a sync

Then, per app:

| app | to pick up a new font |
|-----|-----------------------|
| native Linux apps | restart the app |
| DaVinci Resolve | restart Resolve |
| Affinity / Wine | **fully quit**, then `wineserver -k` |

Affinity is the awkward one: Wine reads the font list **once at process
start**, so closing the window is not enough -- the process lingers (see
`affinity.md`) and keeps the stale list. `wineserver -k` is what actually
clears it. Verified by adding a font to a running prefix: it stayed invisible
through `wineboot -u`, and appeared after a wineserver restart. Deleting
`HKCU\Software\Wine\Fonts\Cache` is **not** needed; the restart alone does it.

## Verifying

    fc-list | grep -c Nextcloud          # fontconfig side
    fc-list : family | grep -i poppins   # is a specific family there

    WINEPREFIX=~/.affinity \
      ~/.local/share/wine-affinity/wine-11.17-amd64/bin/wine \
      reg query 'HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts' \
      | grep -c Nextcloud                # Wine side

## Caveats

* **Variable fonts** (e.g. `JetBrainsMono-VariableFont_wght.ttf`) are in the
  collection. Affinity and Resolve have historically poor variable-font
  support and may show only the default instance, or nothing. Untested here --
  if a family looks wrong or missing in those apps, install the `static/`
  instances instead; most Google Fonts downloads ship both.
* `fc-cache -f` is only needed after files change. `install-fonts` runs it.
* Fonts added while Resolve or Affinity is open will not appear until restart,
  with no error -- it just silently is not in the list.
