#!/usr/bin/env bash
# Install/update Portrait Snap and hand drag-to-edge snapping over to it.
set -euo pipefail
cd "$(dirname "$0")"

backup=~/.config/kwinrc.portraitedgesnap-backup
if [ ! -e "$backup" ]; then
    cp ~/.config/kwinrc "$backup"
    echo "kwinrc backup: $backup"
fi

if kpackagetool6 --type=KWin/Script --show portraitedgesnap >/dev/null 2>&1; then
    kpackagetool6 --type=KWin/Script -u .
else
    kpackagetool6 --type=KWin/Script -i .
fi

kwriteconfig6 --file kwinrc --group Plugins --key portraitedgesnapEnabled true
# Stock edge tiling/maximize would react to the same drags; the script replaces both.
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderTiling false
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderMaximize false

# reload the script so updated code is picked up
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript portraitedgesnap >/dev/null 2>&1 || true
qdbus6 org.kde.KWin /KWin reconfigure
echo "Portrait Edge Snap installed and enabled."
