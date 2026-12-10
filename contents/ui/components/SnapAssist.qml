// Snap Assist picker: shown over the free part of the screen after a snap.
// Lists the other windows as live thumbnails; clicking one emits picked(),
// Esc / clicking elsewhere emits dismissed(). Created by EdgeSnap.qml.

import QtQuick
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

    function open(rect, windows) {
        slotRect = rect;
        candidates = windows;
        active = true;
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
    }

    // Hide without reporting a dismissal (used after a pick / by EdgeSnap)
    function close() {
        active = false;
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
            readonly property real labelHeight: Kirigami.Units.gridUnit * 2
            readonly property real spacing: Kirigami.Units.largeSpacing
            readonly property real availW: scope.width - 2 * spacing
            readonly property real availH: scope.height - 2 * spacing

            // Pick the column count that gives the biggest 16:10 cards that all fit
            readonly property var layout: {
                const n = Math.max(1, count_);
                let best = { cols: 1, w: 0 };
                for (let cols = 1; cols <= n; cols++) {
                    const rows = Math.ceil(n / cols);
                    const cw = availW / cols;
                    const ch = availH / rows;
                    // card = thumbnail (16:10) + label
                    const w = Math.min(cw, (ch - labelHeight) * 1.6);
                    if (w > best.w) best = { cols: cols, w: w };
                }
                const w = Math.max(120, Math.min(best.w, Kirigami.Units.gridUnit * 18));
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
                    radius: Kirigami.Units.cornerRadius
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

                        KWin.WindowThumbnail {
                            id: thumb
                            wId: card.modelData.internalId
                            readonly property real ratio: implicitHeight > 0 ? implicitWidth / implicitHeight : 1.6
                            readonly property real s: Math.min(thumbBox.width / Math.max(1, implicitWidth),
                                                               thumbBox.height / Math.max(1, implicitHeight), 1)
                            width: implicitWidth * s
                            height: implicitHeight * s
                            anchors.centerIn: parent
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
                            width: Kirigami.Units.iconSizes.small
                            height: width
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        PlasmaComponents.Label {
                            text: card.modelData.caption
                            elide: Text.ElideRight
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
