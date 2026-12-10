// Edge Snap 11 entry point. Keep this file tiny and stable: KWin's QML engine
// caches components by URL for the whole session, so an updated main.qml
// would only take effect after re-login. The real script is loaded with a
// cache-busting query instead, so `install.sh` updates apply immediately.

import QtQuick
import org.kde.kwin

Item {
    id: entry
    property var instance: null

    Component.onCompleted: {
        const c = Qt.createComponent(Qt.resolvedUrl("EdgeSnap.qml") + "?t=" + Date.now());
        if (c.status === Component.Error) {
            console.warn("edgesnap11: " + c.errorString());
            return;
        }
        instance = c.createObject(entry);
    }
    Component.onDestruction: {
        if (instance) instance.destroy();
    }
}
