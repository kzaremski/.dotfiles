# ~/.dotfiles: how this repo works, and its traps

Applies to the repo at ~/.dotfiles with manifest.yaml + dotfiles.py.
Captured 2026-09-23.

## Model

`manifest.yaml` lists entries; `dotfiles.py` symlinks repo -> $HOME. Entries
carry labels so one manifest serves several machines:

    dotfiles.py --label omarchy --yes
    dotfiles.py --labels                # what's available
    dotfiles.py --dry-run / --unlink

**Live wins.** When the live system and the repo disagree, the live system is
correct -- copy live into the repo, never the reverse. The repo is frequently
behind.

## System files (outside $HOME)

An entry with `system: true` takes its source from `<repo>/root/` and an
absolute `dest`. These are **copied, never symlinked**, and are excluded from
every link path:

    dotfiles.py --import-system     repo  -> system (root, one auth for all)
    dotfiles.py --export-system     system -> repo  (plain read)

Why copy: /etc/pam.d files must stay root-owned. A symlink into this
user-writable repo would let an unprivileged user rewrite their own auth rules.
`--unlink` never touches system entries.

## TRAP: never track ~/.config/systemd/user as a directory

**This silently disabled 11 services and it was not noticed for 18 hours.**

systemd records "enabled" as symlinks it writes into `.wants/` subdirectories
*inside* that directory. Tracking the directory makes dotfiles.py back it up and
replace it with a symlink to the repo -- destroying every enable-symlink. The
units still exist and `systemctl --user status` looks normal; they simply never
start again.

Casualties that time: omarchy-sleep-lock (so **no lock screen after suspend** --
a security hole), ssh-agent.socket, pipewire-pulse, onedrive, fcitx5, bt-agent,
podman.socket, omarchy-crash-watch, omarchy-recover-internal-monitor,
omarchy-tailscale-receive, omarchy-migrate-notify.

**Track individual unit files instead:**

    - source: .config/systemd/user/ollama.service      # the FILE
      dest: .config/systemd/user/ollama.service

Recovery, if it happens again -- dotfiles.py's backup holds the truth:

    b=~/.dotfiles-backup/.config_systemd_user.backup.<timestamp>
    for u in $(find "$b" -mindepth 2 -type l -printf "%f\n" | sort -u); do
      systemctl --user enable "$u"
    done

The same hazard applies to any directory an application writes its own state
into. Track the file, not the directory.

## Other traps

- **manifest.yaml is indented 2 spaces**, not 4. Reading it through `sed 's/^/  /'`
  makes it look like 4 and anchors then fail to match.
- **A directory entry means the files inside are NOT symlinks** -- the parent is.
  `ls -la` on the file shows a regular file; check the parent before concluding
  something is untracked.
- **Entries can be in the manifest but never linked** if you only ever run with a
  label that doesn't match. `.desktop` files sat as plain files this way, and
  edits to them silently diverged from the repo.
- **`.desktop` Exec= is not shell-expanded** -- `~` and `$HOME` are literal and
  there is no `%h`. Use a bare command name on PATH.

## TRAP: the package lists go stale silently, and nothing warns you

`packages/repo.txt` and `packages/aur.txt` are the rebuild manifest -- the
answer to "if this machine died, could I rebuild it from this repo plus an
Omarchy ISO?". They are written by `dotfiles-packages --save`, which is a manual
step. Nothing runs it on install, nothing checks it, and no part of `omarchy
update` touches it. So the lists quietly drift from reality from the day you
stop running it.

Measured 2026-11-23:

    last packages/ commit   f5658e5, 2026-09-29
    pacman -Qqe             292 explicitly installed
    repo.txt + aur.txt      249 tracked
    untracked               48

Two months of installs missing, including whole toolchains: whisper-cpp, ggml,
blender, freecad, kicad, gparted, krusader, skanpage, netscanner, uxplay,
thunderbird, telegram-desktop, wine, rustup, qemu-user-static, virtio-win,
7zip, chafa, httrack, perl-image-exiftool, gst-plugin-va.

Check it in one line, any time:

    comm -23 <(pacman -Qqe | sort) \
             <(cat packages/*.txt | grep -vE '^\s*#|^\s*$' | sort -u) | wc -l

Related capture traps, both seen in practice:
- A package installed from the AUR can land in `repo.txt` instead of `aur.txt`
  if it has since been adopted into a repo. The lists are split by *where it
  resolves now*, not where it came from.
- Packages installed as dependencies are not explicit and will not appear, which
  is correct -- but it means a tool you rely on can be absent from the manifest
  because something else pulled it in.

## Related

[llm.md](llm.md) for the ollama unit's contents.
[transcription.md](transcription.md) for the speech-to-text toolchain.
