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
    // Same themed, blurred panel as Snap Assist (no colored outline)
    backgroundHints: PlasmaCore.Types.StandardBackground
    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    outputOnly: true
    visible: false

    // Gap between the preview panel and the edges of the snap area
    readonly property int previewPadding: 10

    mainItem: Item {
        width: root.zone ? Math.max(1, root.zone.rect.width - 2 * root.previewPadding - root.margins.left - root.margins.right) : 1
        height: root.zone ? Math.max(1, root.zone.rect.height - 2 * root.previewPadding - root.margins.top - root.margins.bottom) : 1

        // KWin always stacks script windows above normal windows, so the
        // dragged window can't be raised over the preview. Instead, draw a live
        // thumbnail of it inside the preview at its exact screen position: the
        // part of the window over the preview looks like it is in front.
        Loader {
            active: root.zone !== null && root.dragWindow !== null
            sourceComponent: WindowThumbnail {
                wId: root.dragWindow.internalId
                // window position relative to this item (dialog origin + theme margin)
                x: root.dragGeo.x - root.x - root.margins.left
                y: root.dragGeo.y - root.y - root.margins.top
                width: root.dragGeo.width
                height: root.dragGeo.height
            }
        }
    }

    readonly property int triggerDistance: KWin.readConfig("triggerDistance", 10)
    readonly property real cornerRatio: KWin.readConfig("cornerPercent", 10) / 100
    readonly property real portraitSplit: KWin.readConfig("portraitSplitPercent", 50) / 100
    readonly property bool debug: KWin.readConfig("debugLogging", false)
    readonly property bool useSystemColor: KWin.readConfig("useSystemColor", true)
    readonly property color customColor: parseColor(KWin.readConfig("customColor", "61,174,233"))
    readonly property bool enableSnapAssist: KWin.readConfig("enableSnapAssist", true)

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
    property rect dragGeo: Qt.rect(0, 0, 0, 0)   // its frame geometry, updated while dragging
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
        return { mode: mode, output: output, rect: slotRect(mode, output) };
    }

    // Geometry of a snap mode inside the usable area of an output
    function slotRect(mode, output) {
        const a = Workspace.clientArea(KWin.MaximizeArea, output, Workspace.currentDesktop);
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
        return rects[mode];
    }

    // ---- applying ----------------------------------------------------------

    function applyZone(w, z) {
        if (!w || !z || w.deleted) return;
        log("snap " + w.caption + " -> " + z.mode + " on " + z.output.name);
        snapTo(w, z.mode, z.output);
        if (enableSnapAssist && z.mode !== "Maximize")
            Qt.callLater(() => startAssist(w, z.mode, z.output));
    }

    function snapTo(w, mode, output) {
        if (w.minimized) w.minimized = false;
        // Untile first: KWin merges a new quick tile with the current one
        // (e.g. tiled Bottom + Right = BottomRight quarter).
        if (w.tile) w.tile = null;

        // Put the window's centre on the target output (size unchanged) so
        // KWin's quick tile acts on the right screen and restores the old size
        // when the window is dragged out again.
        const f = w.frameGeometry;
        const a = Workspace.clientArea(KWin.MaximizeArea, output, Workspace.currentDesktop);
        if (Workspace.screenAt(Qt.point(f.x + f.width / 2, f.y + f.height / 2)) !== output) {
            const nx = a.x + Math.max(0, (a.width - f.width) / 2);
            const ny = a.y + Math.max(0, (a.height - f.height) / 2);
            w.frameGeometry = Qt.rect(nx, ny, f.width, f.height);
        }

        Workspace.activeWindow = w;
        if (mode === "Maximize") {
            w.setMaximize(true, true);
        } else {
            Workspace["slotWindowQuickTile" + mode]();
        }
    }

    // ---- Snap Assist ---------------------------------------------------------
    // After a half/quarter snap, offer the other windows for the free part of
    // the screen. Quarters are filled one by one.

    property var assist: null       // { output, slots: [mode], chain: [window] }
    property var assistView: null   // SnapAssist.qml instance

    function onCurrentDesktop(w) {
        if (w.onAllDesktops) return true;
        const cur = Workspace.currentDesktop;
        return w.desktops.some(d => d === cur);
    }

    function onCurrentActivity(w) {
        return w.activities.length === 0 || w.activities.indexOf(Workspace.currentActivity) >= 0;
    }

    // A visible window already fills this rect (within a small tolerance)
    function slotOccupied(rect, exclude) {
        const tol = 20;
        const ws = Workspace.stackingOrder;
        for (let i = 0; i < ws.length; i++) {
            const w = ws[i];
            if (exclude.indexOf(w) >= 0 || !w.normalWindow || w.minimized || !onCurrentDesktop(w)) continue;
            const f = w.frameGeometry;
            if (Math.abs(f.x - rect.x) <= tol && Math.abs(f.y - rect.y) <= tol &&
                Math.abs(f.width - rect.width) <= tol && Math.abs(f.height - rect.height) <= tol)
                return true;
        }
        return false;
    }

    // Other windows to offer, most recently used first
    function candidateWindows(exclude) {
        const ws = Workspace.stackingOrder;
        const out = [];
        for (let i = ws.length - 1; i >= 0; i--) {
            const w = ws[i];
            if (exclude.indexOf(w) >= 0) continue;
            if (!w.normalWindow || w.skipTaskbar || w.specialWindow || !w.moveable) continue;
            if (!onCurrentDesktop(w) || !onCurrentActivity(w)) continue;
            out.push(w);
        }
        return out;
    }

    function freeSlots(mode) {
        const opposite = { Left: ["Right"], Right: ["Left"], Top: ["Bottom"], Bottom: ["Top"] };
        if (opposite[mode]) return opposite[mode];
        return ["TopLeft", "TopRight", "BottomLeft", "BottomRight"].filter(m => m !== mode);
    }

    function startAssist(w, mode, output) {
        endAssist();
        if (!w || w.deleted) return;
        assist = { output: output, slots: freeSlots(mode), chain: [w] };
        nextAssistSlot();
    }

    function nextAssistSlot() {
        if (!assist) return;
        while (assist.slots.length > 0) {
            const mode = assist.slots.shift();
            const rect = slotRect(mode, assist.output);
            if (slotOccupied(rect, assist.chain)) {
                log("assist: " + mode + " already occupied");
                continue;
            }
            const windows = candidateWindows(assist.chain);
            if (windows.length === 0) break;
            assist.mode = mode;
            log("assist: offering " + windows.length + " windows for " + mode);
            assistView.accent = useSystemColor ? Kirigami.Theme.highlightColor : customColor;
            assistView.open(rect, windows);
            return;
        }
        endAssist();
    }

    function endAssist() {
        if (assistView) assistView.close();
        assist = null;
    }

    function assistPicked(w) {
        if (!assist) return;
        const mode = assist.mode, output = assist.output;
        assistView.close();
        log("assist: picked " + w.caption + " for " + mode);
        assist.chain.push(w);
        snapTo(w, mode, output);
        Qt.callLater(nextAssistSlot);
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
                root.endAssist();
                if (target.move && root.eligible(target)) {
                    root.dragWindow = target;
                    root.zone = null;
                }
            }
            function onInteractiveMoveResizeStepped() {
                if (root.dragWindow !== target) return;
                root.dragGeo = target.frameGeometry;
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
                if (root.assist && root.assist.chain.indexOf(target) >= 0) root.endAssist();
                delete root.hooks[hookId];
                destroy();
            }
        }
    }

    property Connections workspaceHooks: Connections {
        target: Workspace
        function onWindowAdded(w) { root.hookWindow(w); }
    }

    Component.onDestruction: {
        if (assistView) assistView.destroy();
    }

    Component.onCompleted: {
        const ws = Workspace.stackingOrder;
        for (let i = 0; i < ws.length; i++) hookWindow(ws[i]);

        // Same cache-busting load as main.qml, so updates apply without re-login
        const c = Qt.createComponent(Qt.resolvedUrl("components/SnapAssist.qml") + "?t=" + Date.now());
        if (c.status === Component.Error) {
            console.warn("edgesnap11: " + c.errorString());
        } else {
            assistView = c.createObject(root);
            assistView.picked.connect(assistPicked);
            assistView.dismissed.connect(() => { log("assist: dismissed"); assist = null; });
        }
        log("loaded, preview color: " + (useSystemColor ? "system accent" : customColor));
    }

    // ---- preview overlay ---------------------------------------------------

    onZoneChanged: {
        if (!zone) {
            root.visible = false;
            return;
        }
        const p = previewPadding;
        const r = { x: zone.rect.x + p, y: zone.rect.y + p, width: zone.rect.width - 2 * p, height: zone.rect.height - 2 * p };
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
