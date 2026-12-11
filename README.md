# Edge Snap 11 (KWin script)

Windows‑11‑style drag‑to‑edge snapping for Plasma 6 (Wayland). Portrait monitors get top and bottom halves.

| Drag window to …                   | Landscape monitor | Portrait monitor          |
|------------------------------------|-------------------|---------------------------|
| left / right edge                  | left / right half | upper part → top half, lower part → bottom half |
| bottom edge                        | –                 | bottom half               |
| top edge                           | maximize          | maximize                  |
| corners                            | quarter           | quarter                   |

A blurred preview panel shows where the window will land, with the dragged window drawn in front of it (KWin always stacks script windows above normal ones, so the script shows a live thumbnail of the window there). The window is snapped with KWin's own quick‑tile actions,
so dragging it out restores its old size, and Meta+arrow shortcuts keep working.

## Snap Assist

After you snap a window to a half or a quarter, the free part of the screen shows a blurred panel with live
thumbnails of your other windows (current desktop and activity, minimized ones included). Click one, or pick it with
the arrow keys and Enter, to snap it into that space. After a quarter snap the remaining quarters are offered one after
another. Esc, or a click anywhere outside the thumbnails, closes the panel. Spaces another window already fills are
skipped. Snapping with Meta+arrow keys doesn't open the panel.

KWin's built‑in edge tiling and edge maximize are switched off because they can't be set per screen. This script replaces them.

## Install / update / remove

No need to clone the repo. Install, or update to the latest version:

```bash
curl -fsSL https://raw.githubusercontent.com/dinariox/edge-snap-11/main/setup.sh | bash
```

Remove:

```bash
curl -fsSL https://raw.githubusercontent.com/dinariox/edge-snap-11/main/uninstall.sh | bash
```

Both work from any shell (bash, zsh, fish). Requires `curl`, `tar`, `kpackagetool6`, `kwriteconfig6` and `qdbus6`
(all part of a normal Plasma 6 install).

From a clone of the repo:

```bash
./install.sh     # installs or updates, enables the script, turns off KWin's own edge tiling and maximize
./uninstall.sh   # removes the script and turns KWin's edge tiling and maximize back on
```

The first install saves your original config to `~/.config/kwinrc.edgesnap11-backup`.

## Settings

System Settings → Window Management → KWin Scripts → Edge Snap 11 → configure:
edge trigger distance (px), corner size (% of edge), where the portrait side edge switches from top to bottom (%),
Snap Assist on/off, highlight color for Snap Assist (system accent color by default, or a custom color), debug logging.

## Debugging

```bash
journalctl --user -f | grep edgesnap11
```

## Layout

- `contents/ui/main.qml`: a small entry point. KWin keeps a script's QML in memory for the whole session, keyed by its
  path, so this file loads the real script with a unique URL each time. That way `./install.sh` updates take effect
  right away, without logging out. Keep this file stable: a change to it only applies after the next login.
- `contents/ui/EdgeSnap.qml`: zone detection, snapping, the blurred preview panel and the Snap Assist logic.
- `contents/ui/components/SnapAssist.qml`: the Snap Assist window picker.

KWin also remembers each folder's file list for the session. A **new** `.qml` file added to a folder KWin has already
loaded from is only found after the next login; a file in a new subfolder works right away.
