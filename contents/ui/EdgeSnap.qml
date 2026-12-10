// Edge Snap 11: drag-to-edge snapping that splits portrait monitors into
// top/bottom halves (Windows 11 style) and keeps KWin's usual behavior on
// landscape monitors. Requires KWin's own ElectricBorderTiling and
// ElectricBorderMaximize to be off (install.sh does that), otherwise both
// would react to the same drag.

import QtQuick
import org.kde.kwin
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

// The root object is the preview overlay itself. Loaded by main.qml.
PlasmaCore.Dialog {
    id: root

    title: "Edge Snap 11 Preview"
    location: PlasmaCore.Types.Desktop
    type: PlasmaCore.Dialog.OnScreenDisplay
    backgroundHints: PlasmaCore.Types.NoBackground
    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    outputOnly: true
    visible: false

    mainItem: Rectangle {
        width: root.zone ? root.zone.rect.width : 1
        height: root.zone ? root.zone.rect.height : 1
        color: "transparent"

        // Follow the system color scheme (accent color = highlight color)
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false

        Rectangle {
            readonly property color base: root.useSystemColor ? Kirigami.Theme.highlightColor : root.customColor
            anchors.fill: parent
            anchors.margins: 6
            radius: 10
            color: Qt.alpha(base, 0.25)
            border.color: base
            border.width: 2
        }
    }

    readonly property int triggerDistance: KWin.readConfig("triggerDistance", 10)
    readonly property real cornerRatio: KWin.readConfig("cornerPercent", 10) / 100
    readonly property real portraitSplit: KWin.readConfig("portraitSplitPercent", 50) / 100
    readonly property bool debug: KWin.readConfig("debugLogging", false)
    readonly property bool useSystemColor: KWin.readConfig("useSystemColor", true)
    readonly property color customColor: parseColor(KWin.readConfig("customColor", "61,174,233"))

    // KConfig stores colors as "r,g,b[,a]"; readConfig may also hand back a color or "#rrggbb"
    function parseColor(v) {
        if (typeof v !== "string") return v;
        const parts = v.split(",").map(x => parseInt(x.trim(), 10));
        if (parts.length >= 3 && parts.every(n => !isNaN(n)))
            return Qt.rgba(parts[0] / 255, parts[1] / 255, parts[2] / 255, parts.length > 3 ? parts[3] / 255 : 1);
        return v;
    }

    // Window currently being dragged and the zone under the cursor
    property var dragWindow: null
    property var zone: null   // { mode: string, output: Output, rect: {x,y,width,height} }

    function log(msg) {
        if (debug) console.log("edgesnap11: " + msg);
    }

    function eligible(w) {
        return w && w.normalWindow && w.moveable && !w.fullScreen && !w.specialWindow;
    }

    // ---- zone detection --------------------------------------------------

    function computeZone(pos) {
        const output = Workspace.screenAt(pos);
        if (!output) return null;
        const g = output.geometry;                   // physical edges, for hit-testing
        const a = Workspace.clientArea(KWin.MaximizeArea, output, Workspace.currentDesktop); // usable area, for preview
        const d = triggerDistance;

        const left = pos.x <= g.x + d;
        const right = pos.x >= g.x + g.width - 1 - d;
        const top = pos.y <= g.y + d;
        const bottom = pos.y >= g.y + g.height - 1 - d;
        if (!left && !right && !top && !bottom) return null;

        const portrait = g.height > g.width;
        // corners: near a corner along either edge, like KWin's own corner ratio
        const nearTop = pos.y <= g.y + g.height * cornerRatio;
        const nearBottom = pos.y >= g.y + g.height * (1 - cornerRatio);
        const nearLeft = pos.x <= g.x + g.width * cornerRatio;
        const nearRight = pos.x >= g.x + g.width * (1 - cornerRatio);

        let mode = null;
        if ((left && nearTop) || (top && nearLeft)) mode = "TopLeft";
        else if ((right && nearTop) || (top && nearRight)) mode = "TopRight";
        else if ((left && nearBottom) || (bottom && nearLeft)) mode = "BottomLeft";
        else if ((right && nearBottom) || (bottom && nearRight)) mode = "BottomRight";
        else if (top) mode = "Maximize";
        else if (portrait) {
            if (left || right) mode = pos.y < g.y + g.height * portraitSplit ? "Top" : "Bottom";
            else if (bottom) mode = "Bottom";
        } else {
            if (left) mode = "Left";
            else if (right) mode = "Right";
            // bottom edge on landscape: nothing, same as stock KWin
        }
        if (!mode) return null;

        const hw = Math.round(a.width / 2), hh = Math.round(a.height / 2);
        const rects = {
            Maximize:    { x: a.x,      y: a.y,      width: a.width,      height: a.height },
            Left:        { x: a.x,      y: a.y,      width: hw,           height: a.height },
            Right:       { x: a.x + hw, y: a.y,      width: a.width - hw, height: a.height },
            Top:         { x: a.x,      y: a.y,      width: a.width,      height: hh },
            Bottom:      { x: a.x,      y: a.y + hh, width: a.width,      height: a.height - hh },
            TopLeft:     { x: a.x,      y: a.y,      width: hw,           height: hh },
            TopRight:    { x: a.x + hw, y: a.y,      width: a.width - hw, height: hh },
            BottomLeft:  { x: a.x,      y: a.y + hh, width: hw,           height: a.height - hh },
            BottomRight: { x: a.x + hw, y: a.y + hh, width: a.width - hw, height: a.height - hh },
        };
        return { mode: mode, output: output, rect: rects[mode] };
    }

    // ---- applying ----------------------------------------------------------

    function applyZone(w, z) {
        if (!w || !z || w.deleted) return;
        log("snap " + w.caption + " -> " + z.mode + " on " + z.output.name);

        // Put the window's centre on the target output (size unchanged) so
        // KWin's quick tile acts on the right screen and restores the old size
        // when the window is dragged out again.
        const f = w.frameGeometry;
        const a = Workspace.clientArea(KWin.MaximizeArea, z.output, Workspace.currentDesktop);
        if (Workspace.screenAt(Qt.point(f.x + f.width / 2, f.y + f.height / 2)) !== z.output) {
            const nx = a.x + Math.max(0, (a.width - f.width) / 2);
            const ny = a.y + Math.max(0, (a.height - f.height) / 2);
            w.frameGeometry = Qt.rect(nx, ny, f.width, f.height);
        }

        Workspace.activeWindow = w;
        if (z.mode === "Maximize") {
            w.setMaximize(true, true);
        } else {
            Workspace["slotWindowQuickTile" + z.mode]();
        }
    }

    // ---- per-window signal wiring ----------------------------------------
    // Connections objects are children of this script, so KWin destroys them
    // together with the script on unload/reload (plain JS .connect() handlers
    // would outlive it and throw on every drag).

    property var hooks: ({})   // internalId -> Connections

    function hookWindow(w) {
        if (!w) return;
        const id = String(w.internalId);
        if (hooks[id]) return;
        hooks[id] = windowHooks.createObject(root, { target: w, hookId: id });
    }

    // (declared as properties: Dialog's default property only takes an Item)
    property Component windowHooks: Component {
        Connections {
            property string hookId
            ignoreUnknownSignals: true

            function onInteractiveMoveResizeStarted() {
                if (target.move && root.eligible(target)) {
                    root.dragWindow = target;
                    root.zone = null;
                }
            }
            function onInteractiveMoveResizeStepped() {
                if (root.dragWindow !== target) return;
                root.zone = root.computeZone(Workspace.cursorPos);
            }
            function onInteractiveMoveResizeFinished() {
                if (root.dragWindow !== target) return;
                const w = target, z = root.zone;
                root.dragWindow = null;
                root.zone = null;
                if (z) Qt.callLater(() => root.applyZone(w, z));
            }
            function onClosed() {
                delete root.hooks[hookId];
                destroy();
            }
        }
    }

    property Connections workspaceHooks: Connections {
        target: Workspace
        function onWindowAdded(w) { root.hookWindow(w); }
    }

    Component.onCompleted: {
        const ws = Workspace.stackingOrder;
        for (let i = 0; i < ws.length; i++) hookWindow(ws[i]);
        log("loaded, preview color: " + (useSystemColor ? "system accent" : customColor));
    }

    // ---- preview overlay ---------------------------------------------------

    onZoneChanged: {
        if (!zone) {
            root.visible = false;
            return;
        }
        const r = zone.rect;
        root.width = r.width;
        root.height = r.height;
        root.x = r.x;
        root.y = r.y;
        root.visible = true;
        // re-apply position: the dialog may adjust it when shown
        root.x = r.x;
        root.y = r.y;
    }
}
