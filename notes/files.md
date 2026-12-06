# File manager: Folio replaced Nautilus (Omarchy 4.6.0)

`omarchy 4.5.0-3 -> 4.6.0-1` on 2026-12-04 installed **`folio` 0.8.4** and
**removed `nautilus` and `nautilus-python` outright**. Folio presents itself as
"Files"; upstream is `github.com/omacom/folio`. Qt6/QML, about 5 MB.

Its design goal is worth knowing on this machine: it **never crawls the home
folder in the background**. Folders are read when opened, thumbnails made when
a tile needs one, shared with other apps through `~/.cache/thumbnails`. Given
the I/O stalls here are btrfs write amplification plus an indexer, that is a
point in its favour -- see `storage.md`.

## Three integrations it took over quietly

1. **`inode/directory`** -- `xdg-mime query default inode/directory` is now
   `folio.desktop`.
2. **The FileChooser portal.** The update wrote
   `~/.config/xdg-desktop-portal/hyprland-portals.conf` directly, containing
   `org.freedesktop.impl.portal.FileChooser=folio;gtk`. So open/save dialogs in
   portal apps (Electron, Chromium, Flatpaks) are Folio now. **That file is not
   tracked in this repo** -- edit it there to get the GTK chooser back.
3. **`org.freedesktop.FileManager1`** -- "show in folder" from other apps routes
   to Folio.

## TRAP: old launcher names silently changed meaning

`omarchy-launch-nautilus` still exists, but it is a shim:

    # omarchy:summary=Launch Files (the old name, kept for personal bindings)
    exec omarchy-launch-files "$@"      # -> exec setsid uwsm-app -- folio

So a personal binding written as `{ omarchy = "nautilus" }` keeps working and
now opens Folio. The key did not change; what it launches did. Nothing warns.

## Writing a plugin

`/usr/share/doc/folio/plugins.md` is the reference. The model:

- A plugin is a folder with `manifest.json` plus commands. **Folio never loads
  your code** -- it runs the commands and reads the JSON they print, like a
  thumbnailer. Any language.
- Packaged: `/usr/share/folio/plugins/<id>/`. Yours:
  `~/.local/share/folio/plugins/<id>/`. Same id replaces the packaged one.
- The folder, `manifest.json` and every command must be owned by you and
  **writable by no one else, not even the group**, or Folio skips the plugin
  without saying so.
- A command that hangs is killed; one that prints nonsense is ignored. Either
  way the rows just do not appear and Folio carries on. Keep them fast and make
  them print `{}` or `[]` on any failure rather than erroring.
- Shipped as plugins, so they are worked examples: `dropbox`, `localsend`,
  `tailscale`.

Manifest keys: `poll` (the command whose JSON gives items/statuses/actions,
`every` defaults to 15s, min 5), `section`, `view`, `actions`, `details`.

Poll output has `items`, `places` and `actions`. **`places`** is the one worth
knowing: it puts a status word and icon on sidebar rows Folio already has
(Home's folders, pinned folders, drives). `tone` is `quiet`, `warning` or
`error`. Leave `status` out when there is nothing to say -- up to date is the
normal state and a word there only steals room from the name.

Folio ignores the `state` key, **but a poll printing something new makes it ask
about files again**. That is the only way a per-file "syncing" clears once the
transfer finishes, so put an aggregate state in there even though nothing reads
it.

## What the plugin API cannot do

There is **no per-row emblem or overlay API for the main file list.** A plugin
can mark sidebar rows (`places`) and add rows to the details column for the
selected file (`details`), and that is all. The green-tick-on-every-file look
that the Nautilus Nextcloud extension had is **not reproducible**. Do not go
looking for it again.

## The Nextcloud plugin in this repo

`.local/share/folio/plugins/nextcloud/` -- sidebar status, a details row per
file, and a Share entry. It talks to the desktop client's socket at
`$XDG_RUNTIME_DIR/Nextcloud/socket`, the same API the old Nautilus extension
used. See `nextcloud.md` for the protocol.
