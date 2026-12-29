pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk
import "AtmospherePresets.js" as Presets

BarFace {
    id: root

    padding: root.isVertical ? root.s(4) : root.s(10)

    readonly property var svc: (plugin && plugin.main && plugin.main.atmosphereService) ? plugin.main.atmosphereService : null
    readonly property string activeScene: svc ? svc.activeScene : "aurora"
    readonly property string activeIcon: svc ? svc.activeIcon : "󰖐"
    readonly property bool isRunning: svc ? svc.shouldAnimate : true
    readonly property bool showLabel: svc ? svc.showBarLabel : true

    function sceneLabel(id) {
        let m = Presets.SCENE_META[id];
        if (!m) return id;
        return plugin ? plugin.t(m.labelKey, m.fallback) : m.fallback;
    }

    property real _iconPop: 1.0
    property real _tapBounce: 1.0
    property bool _ready: false

    Component.onCompleted: _ready = true

    onActiveIconChanged: {
        if (_ready && !isPreview) iconPopAnim.restart();
    }

    SequentialAnimation {
        id: iconPopAnim
        NumberAnimation { target: root; property: "_iconPop"; to: 1.22; duration: 90; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "_iconPop"; to: 1.0; duration: 190; easing.type: Easing.OutBack }
    }

    SequentialAnimation {
        id: tapBounceAnim
        NumberAnimation { target: root; property: "_tapBounce"; to: 0.92; duration: 70; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "_tapBounce"; to: 1.0; duration: 170; easing.type: Easing.OutBack }
    }

    HoverHandler {
        id: barHover
        enabled: !root.isPreview
    }

    tooltip: {
        if (!plugin) return "";
        let state = isRunning
            ? sceneLabel(activeScene)
            : plugin.t("status_paused", "Paused");
        return plugin.t("bar_tooltip", "Atmosphere · {state}\nClick: controls · Middle-click: pause · Scroll: switch scene")
            .replace("{state}", state);
    }

    onClicked: {
        if (root.isPreview) return;
        tapBounceAnim.restart();
        root.togglePopup("control");
    }

    onMiddleClicked: {
        if (root.isPreview) return;
        tapBounceAnim.restart();
        if (svc) svc.toggleEnabled();
    }

    onScrolled: function(delta) {
        if (root.isPreview || !svc) return;
        iconPopAnim.restart();
        if (delta > 0) svc.cyclePreset(-1);
        else if (delta < 0) svc.cyclePreset(1);
    }

    // Single Loader keeps BarFace childrenRect aligned cleanly in both bar orientations
    Loader {
        id: layoutLoader
        sourceComponent: root.isVertical ? verticalFace : horizontalFace
        scale: root._tapBounce * (barHover.hovered ? 1.03 : 1.0)
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
    }

    Component {
        id: horizontalFace

        RowLayout {
            spacing: root.s(6)
            height: root.barHeight

            Item {
                Layout.preferredWidth: root.s(18)
                Layout.preferredHeight: root.s(18)
                Layout.alignment: Qt.AlignVCenter

                PluginIcon {
                    anchors.centerIn: parent
                    scale: root._iconPop
                    text: root.activeIcon
                    font.pixelSize: root.s(14)
                    color: {
                        if (!root.plugin || !root.plugin.theme) return "#cba6f7";
                        return root.isRunning ? root.plugin.theme.mauve : root.plugin.theme.subtext0;
                    }
                    Behavior on color { ColorAnimation { duration: 180 } }
                }
            }

            PluginText {
                Layout.alignment: Qt.AlignVCenter
                visible: root.showLabel
                text: root.isRunning
                    ? root.sceneLabel(root.activeScene)
                    : (root.plugin ? root.plugin.t("status_paused", "Paused") : "Paused")
                textFormat: Text.PlainText
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: root.s(12)
                font.weight: Font.Medium
                color: {
                    if (!root.plugin || !root.plugin.theme) return "#cdd6f4";
                    return root.isRunning ? root.plugin.theme.text : root.plugin.theme.subtext0;
                }
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }
    }

    Component {
        id: verticalFace

        Item {
            width: root.barHeight
            height: root.s(22)

            PluginIcon {
                anchors.centerIn: parent
                scale: root._iconPop
                text: root.activeIcon
                font.pixelSize: root.s(14)
                color: {
                    if (!root.plugin || !root.plugin.theme) return "#cba6f7";
                    return root.isRunning ? root.plugin.theme.mauve : root.plugin.theme.subtext0;
                }
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }
    }
}
