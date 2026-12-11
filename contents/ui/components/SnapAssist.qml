// Snap Assist picker: shown over the free part of the screen after a snap.
// Lists the other windows as live thumbnails; clicking one emits picked(),
// Esc / clicking elsewhere emits dismissed(). Created by EdgeSnap.qml.

import QtQuick
import QtQuick.Effects
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore

PlasmaCore.Dialog {
    id: assist

    // Input from EdgeSnap.qml
    property var slotRect: ({ x: 0, y: 0, width: 1, height: 1 })
    property var candidates: []
    property color accent: Kirigami.Theme.highlightColor

    // Gap between the panel and the edges of the free area
    readonly property int padding: 16

    // Timing: short pause after the snap before the picker appears, then a
    // fade + slight zoom in
    readonly property int openDelay: 100
    readonly property int fadeDuration: 200

    signal picked(var window)
    signal dismissed()

    // true while the picker is open on purpose; distinguishes our own hide()
    // from KWin hiding it because it lost focus
    property bool active: false

    title: "Edge Snap 11 Assist"
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.OnScreenDisplay
    backgroundHints: PlasmaCore.Types.StandardBackground   // themed + blurred by KWin
    // Qt.Popup: KWin never gives script windows normal keyboard focus, but it
    // forwards keys to internal popups and closes them on any click outside
    // (or when another window gets activated). That gives us Esc + click-away.
    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.Popup
    hideOnWindowDeactivate: true
    visible: false

    function open(slot, windows) {
        pending = { slot: slot, windows: windows };
        active = true;
        delayTimer.restart();
    }

    property var pending: null
    property Timer delayTimer: Timer {
        interval: assist.openDelay
        onTriggered: assist.showNow()
    }

    // Clicking another window during the delay cancels the picker
    property Connections pendingHooks: Connections {
        target: KWin.Workspace
        function onWindowActivated() {
            if (assist.pending) assist.dismiss();
        }
    }

    property NumberAnimation fadeIn: NumberAnimation {
        target: assist
        property: "opacity"
        from: 0
        to: 1
        duration: assist.fadeDuration
        easing.type: Easing.OutCubic
    }

    function showNow() {
        if (!pending) return;
        const slot = pending.slot;
        candidates = pending.windows;
        pending = null;
        const rect = { x: slot.x + padding, y: slot.y + padding,
                       width: slot.width - 2 * padding, height: slot.height - 2 * padding };
        slotRect = rect;
        opacity = 0;
        grid.scale = 0.96;
        width = rect.width;
        height = rect.height;
        x = rect.x;
        y = rect.y;
        visible = true;
        x = rect.x;   // the dialog may move itself when shown
        y = rect.y;
        grid.currentIndex = -1;
        requestActivate();
        scope.forceActiveFocus();
        fadeIn.restart();
        zoomIn.restart();
    }

    // Hide without reporting a dismissal (used after a pick / by EdgeSnap)
    function close() {
        active = false;
        pending = null;
        delayTimer.stop();
        fadeIn.stop();
        zoomIn.stop();
        visible = false;
    }

    function dismiss() {
        if (!active) return;
        close();
        dismissed();
    }

    onVisibleChanged: {
        if (!visible && active) {   // lost focus: click somewhere else
            active = false;
            dismissed();
        }
    }

    mainItem: FocusScope {
        id: scope
        width: Math.max(1, assist.slotRect.width - assist.margins.left - assist.margins.right)
        height: Math.max(1, assist.slotRect.height - assist.margins.top - assist.margins.bottom)
        focus: true

        Keys.onEscapePressed: assist.dismiss()

        // Click on empty space closes the picker
        MouseArea {
            anchors.fill: parent
            onClicked: assist.dismiss()
        }

        GridView {
            id: grid
            readonly property int count_: assist.candidates.length
            readonly property real labelHeight: Kirigami.Units.gridUnit * 2.5
            readonly property real spacing: Kirigami.Units.largeSpacing
            readonly property real availW: scope.width - 2 * spacing
            readonly property real availH: scope.height - 2 * spacing

            // Pick the column count that gives the biggest 16:10 cards that all fit.
            // Cards are up to ~36 grid units wide and only get smaller when they
            // wouldn't fit; on a tie, prefer more columns (side by side).
            readonly property var layout: {
                const n = Math.max(1, count_);
                const maxW = Kirigami.Units.gridUnit * 36;
                let best = { cols: 1, w: 0 };
                for (let cols = 1; cols <= n; cols++) {
                    const rows = Math.ceil(n / cols);
                    const cw = availW / cols;
                    const ch = availH / rows;
                    // card = thumbnail (16:10) + label
                    const w = Math.min(maxW, cw, (ch - labelHeight) * 1.6);
                    if (w >= best.w - 0.5) best = { cols: cols, w: w };
                }
                const w = Math.max(120, best.w);
                return { cols: best.cols, w: w, h: (w - spacing) / 1.6 + labelHeight + spacing };
            }

            width: Math.min(availW, layout.cols * layout.w)
            height: Math.min(availH, Math.ceil(Math.max(1, count_) / layout.cols) * layout.h)
            anchors.centerIn: parent
            cellWidth: layout.w
            cellHeight: layout.h
            focus: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationWraps: true
            model: assist.candidates

            NumberAnimation on scale {
                id: zoomIn
                running: false
                from: 0.96
                to: 1
                duration: assist.fadeDuration
                easing.type: Easing.OutCubic
            }

            Keys.onReturnPressed: if (currentIndex >= 0) assist.picked(model[currentIndex])
            Keys.onEnterPressed: if (currentIndex >= 0) assist.picked(model[currentIndex])
            Keys.onEscapePressed: assist.dismiss()

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool current: hover.hovered || GridView.isCurrentItem
                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: grid.spacing / 2
                    radius: Kirigami.Units.cornerRadius * 2
                    color: card.current ? Qt.alpha(assist.accent, 0.25) : "transparent"
                    border.color: card.current ? assist.accent : "transparent"
                    border.width: 2

                    Item {
                        id: thumbBox
                        anchors {
                            left: parent.left; right: parent.right; top: parent.top
                            bottom: label.top
                            margins: Kirigami.Units.smallSpacing
                        }

                        // Thumbnail with rounded corners: render it into a layer
                        // and mask that layer with a rounded rectangle
                        Item {
                            id: thumbClip
                            readonly property real s: Math.min(thumbBox.width / Math.max(1, thumb.implicitWidth),
                                                               thumbBox.height / Math.max(1, thumb.implicitHeight), 1)
                            width: Math.round(thumb.implicitWidth * s)
                            height: Math.round(thumb.implicitHeight * s)
                            anchors.centerIn: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: thumbMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }

                            KWin.WindowThumbnail {
                                id: thumb
                                anchors.fill: parent
                                wId: card.modelData.internalId
                            }
                        }
                        Item {
                            id: thumbMask
                            width: thumbClip.width
                            height: thumbClip.height
                            visible: false
                            layer.enabled: true
                            Rectangle {
                                anchors.fill: parent
                                radius: Kirigami.Units.cornerRadius * 2
                            }
                        }
                    }

                    Row {
                        id: label
                        anchors {
                            left: parent.left; right: parent.right; bottom: parent.bottom
                            margins: Kirigami.Units.smallSpacing
                        }
                        height: grid.labelHeight - Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            id: icon
                            source: card.modelData.icon
                            width: Kirigami.Units.iconSizes.smallMedium
                            height: width
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        PlasmaComponents.Label {
                            text: card.modelData.caption
                            elide: Text.ElideRight
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                            width: label.width - icon.width - label.spacing
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                HoverHandler { id: hover }
                TapHandler {
                    onTapped: assist.picked(card.modelData)
                }
            }
        }
    }
}
