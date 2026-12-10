#!/usr/bin/env bash
# Remove Edge Snap 11 and give drag-to-edge snapping back to KWin.
set -euo pipefail
kwriteconfig6 --file kwinrc --group Plugins --key edgesnap11Enabled false
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderTiling true
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderMaximize true
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript edgesnap11 >/dev/null 2>&1 || true
kpackagetool6 --type=KWin/Script -r edgesnap11 || true
qdbus6 org.kde.KWin /KWin reconfigure
echo "Edge Snap 11 removed; KWin's own edge snapping is back on."
