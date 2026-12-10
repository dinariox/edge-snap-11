# Portrait Edge Snap (KWin script)

Windows‑11‑style drag‑to‑edge snapping for Plasma 6 (Wayland). Portrait monitors get top and bottom halves.

| Drag window to …                   | Landscape monitor | Portrait monitor          |
|------------------------------------|-------------------|---------------------------|
| left / right edge                  | left / right half | upper part → top half, lower part → bottom half |
| bottom edge                        | –                 | bottom half               |
| top edge                           | maximize          | maximize                  |
| corners                            | quarter           | quarter                   |

A preview outline shows where the window will land. The window is snapped with KWin's own quick‑tile actions,
so dragging it out restores its old size, and Meta+arrow shortcuts keep working.

KWin's built‑in edge tiling and edge maximize are switched off because they can't be set per screen. This script replaces them.

## Install / update / remove

```bash
./install.sh     # installs or updates, enables the script, turns off KWin's own edge tiling and maximize
./uninstall.sh   # removes the script and turns KWin's edge tiling and maximize back on
```

The first install saves your original config to `~/.config/kwinrc.portraitedgesnap-backup`.

## Settings

System Settings → Window Management → KWin Scripts → Portrait Edge Snap → configure:
edge trigger distance (px), corner size (% of edge), where the portrait side edge switches from top to bottom (%), debug logging.

## Debugging

```bash
journalctl --user -f | grep portraitedgesnap
```

Note: KWin keeps QML files in memory. If a broken `main.qml` was loaded once, it keeps showing the old error until
you log out and back in, even after the file is fixed.
