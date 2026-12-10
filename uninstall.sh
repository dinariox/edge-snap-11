#!/usr/bin/env bash
# Remove Portrait Snap and give drag-to-edge snapping back to KWin.
set -euo pipefail
kwriteconfig6 --file kwinrc --group Plugins --key portraitedgesnapEnabled false
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderTiling true
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderMaximize true
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript portraitedgesnap >/dev/null 2>&1 || true
kpackagetool6 --type=KWin/Script -r portraitedgesnap || true
qdbus6 org.kde.KWin /KWin reconfigure
echo "Portrait Edge Snap removed; KWin's own edge snapping is back on."
