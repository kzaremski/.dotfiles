# Nextcloud desktop client: the traps

Written after a day that permanently deleted ~29,000 local files. Nothing was
lost, but only because the server copy was intact. Read this before touching a
folder sync connection.

Server host, account and credentials are deliberately **not** in this repo.

## The rule that bites

When the client finds a path that is **in its database, present on disk, and
absent on the server**, it deletes the local copy. In the sync log that triple
appears literally:

    valid: true/true/false        # db / local / remote

That is not a bug, it is the design: the remote is the truth. The danger is
everything that can make the remote "absent" without you deleting anything --
above all **renaming the folder server-side**, or pointing a pair at a path
that later moves.

**`moveToTrash` defaults to false.** Those deletions are permanent, with no
trash to restore from. Set it in `~/.config/Nextcloud/nextcloud.cfg`:

    moveToTrash=true

Do it while the client is stopped; it rewrites the file on exit.

## TRAP: two sync pairs on one account

The client happily runs several folder sync connections per account, and only
checks that their **local** paths do not overlap. Two pairs can cover the same
remote path, or a parent and its child:

    0\Folders\1\localPath=.../Documents    targetPath=/Documents
    0\Folders\2\localPath=.../Nextcloud    targetPath=/

The usual patch is to deselect the child from the parent's selective sync. That
works -- but it leaves a pair whose entire existence depends on one remote
folder keeping its name. Rename that folder on the server and the dedicated
pair wipes its local tree.

**Selective sync only stops syncing. It never deletes, and it is not a
safety net.** It also does not survive removing the account: the deselect list
lives in the folder's journal database, not in the config.

## Rescue the deselect list before any rebuild

    sqlite3 "file:$SYNC_ROOT/.sync_<id>.db?immutable=1" \
      "select path from selectivesync where type=1 order by path;"

`type` is 1 = deselected (blacklist), 2 = whitelist, 3 = undecided. Save that
output somewhere outside the sync root before you remove anything, or you will
be re-ticking boxes from memory.

## Renames keep their fileid, so they are cheap

Every entry carries an `oc:fileid` that survives a server-side MOVE. The client
matches on it and does a **local rename** rather than deleting and
re-downloading. Check it before and after a rename -- if the id is the same, it
was a true move and no data was copied:

    PROPFIND <dav>/<folder>/  Depth: 0
      <d:prop><oc:fileid/><oc:size/></d:prop>

If the id *changed*, something copied and deleted instead, and the gigabytes
really are moving.

## Verify the server yourself, do not trust the journal

The client's journal is its own opinion. WebDAV is the truth. Keep credentials
in a mode-0600 file outside the repo and feed them to curl **on stdin**, never
on argv (it shows in `/proc`) and never in the environment:

    . "$CREDS"                         # sets USERNAME / PASSWORD, not exported
    cred() { printf 'user = "%s:%s"\n' "$USERNAME" "$PASSWORD"; }
    cred | curl -K - -s -X PROPFIND -H 'Depth: 1' "$DAV/<folder>/"

`Depth: infinity` gives a whole subtree, which is how to compare a recursive
file count against `find -type f` locally. Counting `<d:response>` elements
needs `grep -o ... | wc -l`: the XML arrives as one line, so `grep -c` returns
1 and silently lies.

## A clean rebuild

Stop the client first (by PID; it rewrites config on exit), then:

    ~/.config/Nextcloud/              # config, logs, account
    $SYNC_ROOT/.sync_*.db{,-shm,-wal} # the journals
    $SYNC_ROOT/.nextcloudsync.log
    ~/.local/share/Nextcloud/
    ~/.cache/Nextcloud/

Leaving a stale journal in the sync root is what produces *"… is already being
used as a sync folder"* in the setup wizard, and worse, risks the client
reading an old file list whose paths no longer exist on the server.

In the wizard, **"Synchronize everything" shows the real total** -- check that
number before clicking it. Prefer "Choose what to sync".

## The socket API (file-manager integration)

The client exposes a Unix socket while it runs:

    $XDG_RUNTIME_DIR/Nextcloud/socket

Line protocol, plain text. On connect it announces its roots unprompted:

    REGISTER_PATH:/path/to/sync/root

Then it answers requests:

    RETRIEVE_FILE_STATUS:<abs path>   ->  STATUS:<state>:<abs path>
    RETRIEVE_FOLDER_STATUS:<abs path>
    COPY_PRIVATE_LINK:<abs path>      ->  client puts the link on the clipboard
    GET_STRINGS                       ->  STRING:<KEY>:<text>, menu labels

States: `OK`, `SYNC`, `NEW`, `IGNORE`, `WARN`, `ERROR`, `NOP`. A state may carry
suffixes, e.g. `OK+SWM` for shared-with-me -- split on `+`. `NOP` means the
client has nothing to say; treat it as "no answer", not as a status worth
showing.

Discover the roots from the greeting rather than hardcoding them, and read on a
deadline rather than a fixed sleep -- the answers are usually instant, and a
fixed `sleep` turned a 39 ms command into a 1.2 s one.

This is the API the old Nautilus extension used, and it is what the Folio
plugin in this repo uses: `.local/share/folio/plugins/nextcloud/`. See
`files.md`.
