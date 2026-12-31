pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables
import "AtmospherePresets.js" as Presets

Popup {
    id: root
    focus: true

    readonly property var svc: (plugin && plugin.main && plugin.main.atmosphereService) ? plugin.main.atmosphereService : null
    readonly property var theme: plugin ? plugin.theme : null
    readonly property real elementOpacity: (theme && theme.elementOpacity !== undefined) ? theme.elementOpacity : 1.0
    readonly property bool liquidGlass: theme ? Boolean(theme.liquidGlass) : false
    function s(v) { return plugin ? plugin.s(v) : v; }
    function t(k, fb) { return plugin ? plugin.t(k, fb) : fb; }
    function surf(c) { return liquidGlass ? c : Qt.alpha(c, elementOpacity); }
    function chipBg(c) { return Qt.alpha(c, liquidGlass ? 0.35 : elementOpacity); }

    property real introFrame: 0.0
    property real introHeader: 0.0
    property real introPreview: 0.0
    property real introGrid: 0.0
    property real introControls: 0.0
    property var _exitCallback: null

    function _resetIntro() {
        introFrame = 0.0;
        introHeader = 0.0;
        introPreview = 0.0;
        introGrid = 0.0;
        introControls = 0.0;
    }

    function startExit(onFinished) {
        introAnim.stop();
        _exitCallback = onFinished || null;
        exitAnim.restart();
    }

    ParallelAnimation {
        id: introAnim
        NumberAnimation { target: root; property: "introFrame"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 20 }
            NumberAnimation { target: root; property: "introHeader"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 50 }
            NumberAnimation { target: root; property: "introPreview"; from: 0.0; to: 1.0; duration: 230; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 85 }
            NumberAnimation { target: root; property: "introGrid"; from: 0.0; to: 1.0; duration: 240; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 115 }
            NumberAnimation { target: root; property: "introControls"; from: 0.0; to: 1.0; duration: 250; easing.type: Easing.OutCubic }
        }
    }

    SequentialAnimation {
        id: exitAnim
        NumberAnimation { target: root; property: "introFrame"; to: 0.0; duration: 135; easing.type: Easing.InCubic }
        ScriptAction {
            script: {
                let cb = root._exitCallback;
                root._exitCallback = null;
                if (typeof cb === "function") cb();
            }
        }
    }

    onShownChanged: {
        if (shown) {
            exitAnim.stop();
            _exitCallback = null;
            _resetIntro();
            introAnim.restart();
        } else {
            introAnim.stop();
        }
    }

    Component.onCompleted: {
        if (shown) {
            _resetIntro();
            introAnim.restart();
        }
    }

    Component.onDestruction: {
        introAnim.stop();
        exitAnim.stop();
    }

    Keys.onEscapePressed: function(event) {
        root.close();
        event.accepted = true;
    }

    function presetLabel(id) {
        let m = Presets.SCENE_META[id];
        return m ? t(m.labelKey, m.fallback) : id;
    }

    readonly property string statusBadgeText: {
        if (!svc) return "";
        if (!svc.active) return t("status_paused", "Paused");
        if (svc.pauseReason === "battery") return t("status_battery", "Battery saver");
        if (svc.pauseReason === "windows") return t("status_windows", "Desktop only");
        if (svc.preset === "auto") {
            let activeName = presetLabel(svc.activeScene);
            let extra = (svc.weatherReady && svc.weatherTemp) ? (" · " + svc.weatherTemp) : "";
            return t("preset_auto", "Auto") + " → " + activeName + extra;
        }
        return presetLabel(svc.activeScene);
    }

    Item {
        id: popupFrame
        anchors.fill: parent
        opacity: root.introFrame
        scale: 0.95 + 0.05 * root.introFrame
        transform: Translate { y: root.s(10) * (1.0 - root.introFrame) }
        readonly property Item glassBackdropItem: bgBlur

        // Themed popup background with global blur & liquid glass support
        Rectangle {
            id: popupBg
            anchors.fill: parent
            radius: root.theme ? (root.theme.clampedBorderRadius !== undefined ? root.theme.clampedBorderRadius : root.theme.borderRadius) : 12
            color: root.theme ? Qt.alpha(root.theme.base, root.elementOpacity) : "#1e1e2e"

            WallpaperBlur {
                id: bgBlur
                z: -1
                anchors.fill: parent
                radius: parent.radius
                surfaceEnabled: root.shown
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(14)
            spacing: root.s(10)

            // --- Header ---
            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(8)
                opacity: root.introHeader
                transform: Translate { y: root.s(5) * (1.0 - root.introHeader) }

                Rectangle {
                    Layout.preferredWidth: root.s(30)
                    Layout.preferredHeight: root.s(30)
                    radius: root.s(8)
                    color: root.theme
                        ? Qt.tint(root.theme.surface1, Qt.alpha(root.theme.mauve, (root.svc && root.svc.shouldAnimate) ? 0.28 : 0.08))
                        : "#313244"
                    Behavior on color { ColorAnimation { duration: 180 } }

                    PluginIcon {
                        anchors.centerIn: parent
                        text: root.svc ? root.svc.activeIcon : "󰖐"
                        font.pixelSize: root.s(16)
                        color: (root.theme && root.svc && root.svc.shouldAnimate)
                            ? root.theme.mauve
                            : (root.theme ? root.theme.subtext0 : "#a6adc8")
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    PluginText {
                        text: root.t("name", "Atmosphere")
                        textFormat: Text.PlainText
                        font.pixelSize: root.s(14)
                        font.weight: Font.Bold
                    }

                    PluginText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.statusBadgeText
                        textFormat: Text.PlainText
                        font.pixelSize: root.s(10.5)
                        color: root.theme ? root.theme.subtext0 : "#a6adc8"
                    }
                }

                PluginSwitch {
                    plugin: root.plugin
                    settingKey: "enabled"
                    defaultValue: true
                }
            }

            // --- Live Mini Stage Preview ---
            PluginCard {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(104)
                clip: true
                opacity: root.introPreview
                transform: Translate { y: root.s(6) * (1.0 - root.introPreview) }

                // Deep ambient sky backdrop inside preview card so all scenes pop in both Light & Dark themes
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#111626" }
                        GradientStop { position: 1.0; color: "#1d2438" }
                    }
                }

                AtmosphereEngine {
                    anchors.fill: parent
                    mini: true
                    scene: root.svc ? root.svc.activeScene : "aurora"
                    stormActive: root.svc ? root.svc.stormActive : false
                    running: root.shown && !!root.svc && root.svc.active
                    intensity: root.svc ? root.svc.intensity : 70
                    speed: root.svc ? root.svc.speed : 100
                    masterOpacity: root.svc ? (root.svc.opacityPct / 100.0) : 0.85
                    wind: root.svc ? root.svc.wind : 15
                    themePalette: root.svc ? root.svc.themePalette : null
                }

                // Subtle horizon silhouette inside preview
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: root.s(26)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: "#880b0e18" }
                    }
                }

                // Active scene pill overlay inside preview
                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: root.s(8)
                    height: root.s(22)
                    width: previewPillRow.implicitWidth + root.s(14)
                    radius: height / 2
                    color: "#b8111626"

                    RowLayout {
                        id: previewPillRow
                        anchors.centerIn: parent
                        spacing: root.s(5)

                        PluginIcon {
                            text: root.svc ? root.svc.activeIcon : "󰖐"
                            font.pixelSize: root.s(11.5)
                            color: "#e2e8f0"
                        }

                        PluginText {
                            text: root.svc ? root.presetLabel(root.svc.activeScene) : "Aurora"
                            textFormat: Text.PlainText
                            font.pixelSize: root.s(10.5)
                            font.weight: Font.DemiBold
                            color: "#f8fafc"
                        }
                    }
                }

                // Layer pill in bottom-right of preview
                Rectangle {
                    id: layerTogglePill
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: root.s(8)
                    height: root.s(22)
                    width: layerPillRow.implicitWidth + root.s(14)
                    radius: height / 2
                    scale: layerMouse.pressed ? 0.93 : (layerHover.hovered ? 1.04 : 1.0)
                    color: layerHover.hovered ? "#d8252d45" : "#b8111626"

                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }
                    Behavior on color { ColorAnimation { duration: 140 } }

                    HoverHandler { id: layerHover }

                    RowLayout {
                        id: layerPillRow
                        anchors.centerIn: parent
                        spacing: root.s(4)

                        PluginIcon {
                            text: (root.svc && root.svc.displayLayer === "top") ? "󰕮" : "󰸉"
                            font.pixelSize: root.s(11)
                            color: "#cbd5e1"
                        }

                        PluginText {
                            text: (root.svc && root.svc.displayLayer === "top")
                                ? root.t("layer_top_short", "Overlay")
                                : root.t("layer_bottom_short", "Wallpaper")
                            textFormat: Text.PlainText
                            font.pixelSize: root.s(10)
                            font.weight: Font.Medium
                            color: "#e2e8f0"
                        }
                    }

                    MouseArea {
                        id: layerMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.svc) {
                                root.svc.setOption("layer", root.svc.displayLayer === "top" ? "bottom" : "top");
                            }
                        }
                    }
                }
            }

            // --- 2x4 Preset Grid ---
            PluginCard {
                Layout.fillWidth: true
                implicitHeight: presetGrid.implicitHeight + root.s(14)
                baseColor: root.surf(root.theme ? root.theme.surface0 : "#313244")
                opacity: root.introGrid
                transform: Translate { y: root.s(6) * (1.0 - root.introGrid) }

                GridLayout {
                    id: presetGrid
                    anchors.fill: parent
                    anchors.margins: root.s(7)
                    columns: 4
                    columnSpacing: root.s(6)
                    rowSpacing: root.s(6)

                    Repeater {
                        model: Presets.PRESET_ORDER

                        delegate: Rectangle {
                            id: presetTile
                            required property string modelData
                            readonly property var meta: Presets.SCENE_META[modelData]
                            readonly property bool selected: root.svc && root.svc.preset === modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(54)
                            radius: root.theme ? root.theme.borderRadius : 8
                            scale: tileMouse.pressed ? 0.94 : (tileHover.hovered ? 1.035 : 1.0)
                            color: {
                                if (presetTileGlass.active) return "transparent";
                                if (!root.theme) return selected ? "#cba6f7" : "#313244";
                                if (selected) return root.chipBg(Qt.tint(root.theme.surface1, Qt.alpha(root.theme.mauve, 0.30)));
                                if (tileHover.hovered) return root.chipBg(root.theme.surface2);
                                return root.chipBg(root.theme.surface1);
                            }

                            GlassFill {
                                id: presetTileGlass
                                z: -1
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: {
                                    if (!root.theme) return "#313244";
                                    if (presetTile.selected) return Qt.tint(root.theme.surface1, Qt.alpha(root.theme.mauve, 0.36));
                                    if (tileHover.hovered) return root.theme.surface2;
                                    return root.theme.surface1;
                                }
                                tintAmount: presetTile.selected ? 0.34 : (tileHover.hovered ? 0.30 : 0.22)
                            }

                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            HoverHandler { id: tileHover }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: root.s(3)

                                PluginIcon {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: presetTile.meta ? presetTile.meta.icon : "󰖐"
                                    font.pixelSize: root.s(17)
                                    color: presetTile.selected
                                        ? (root.theme ? root.theme.mauve : "#cba6f7")
                                        : (root.theme ? root.theme.text : "#cdd6f4")
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                PluginText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.presetLabel(presetTile.modelData)
                                    textFormat: Text.PlainText
                                    font.pixelSize: root.s(10)
                                    font.weight: presetTile.selected ? Font.Bold : Font.Medium
                                    color: presetTile.selected
                                        ? (root.theme ? root.theme.mauve : "#cba6f7")
                                        : (root.theme ? root.theme.subtext0 : "#a6adc8")
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }

                            // Tiny palette dot in top-right corner
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: root.s(6)
                                width: root.s(5)
                                height: root.s(5)
                                radius: width / 2
                                color: presetTile.meta ? presetTile.meta.accent : "#89b4fa"
                                opacity: presetTile.selected ? 1.0 : 0.6
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.svc) root.svc.selectPreset(presetTile.modelData)
                            }
                        }
                    }
                }
            }

            // --- Tuning Sliders Card ---
            PluginCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                baseColor: root.surf(root.theme ? root.theme.surface0 : "#313244")
                opacity: root.introControls
                transform: Translate { y: root.s(6) * (1.0 - root.introControls) }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: root.s(10)
                    spacing: root.s(7)

                    // Intensity
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(2)
                        RowLayout {
                            Layout.fillWidth: true
                            PluginText {
                                text: root.t("setting_intensity", "Intensity")
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                color: root.theme ? root.theme.subtext0 : "#a6adc8"
                            }
                            Item { Layout.fillWidth: true }
                            PluginText {
                                text: Math.round(intensitySlider.effectiveValue) + "%"
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                font.weight: Font.DemiBold
                            }
                        }
                        PluginSlider {
                            id: intensitySlider
                            Layout.fillWidth: true
                            plugin: root.plugin
                            settingKey: "intensity"
                            from: 20
                            to: 100
                            stepSize: 5
                            defaultValue: 70
                        }
                    }

                    // Speed
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(2)
                        RowLayout {
                            Layout.fillWidth: true
                            PluginText {
                                text: root.t("setting_speed", "Speed")
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                color: root.theme ? root.theme.subtext0 : "#a6adc8"
                            }
                            Item { Layout.fillWidth: true }
                            PluginText {
                                text: Math.round(speedSlider.effectiveValue) + "%"
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                font.weight: Font.DemiBold
                            }
                        }
                        PluginSlider {
                            id: speedSlider
                            Layout.fillWidth: true
                            plugin: root.plugin
                            settingKey: "speed"
                            from: 30
                            to: 180
                            stepSize: 10
                            defaultValue: 100
                        }
                    }

                    // Opacity
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(2)
                        RowLayout {
                            Layout.fillWidth: true
                            PluginText {
                                text: root.t("setting_opacity", "Opacity")
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                color: root.theme ? root.theme.subtext0 : "#a6adc8"
                            }
                            Item { Layout.fillWidth: true }
                            PluginText {
                                text: Math.round(opacitySlider.effectiveValue) + "%"
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                font.weight: Font.DemiBold
                            }
                        }
                        PluginSlider {
                            id: opacitySlider
                            Layout.fillWidth: true
                            plugin: root.plugin
                            settingKey: "opacity"
                            from: 20
                            to: 100
                            stepSize: 5
                            defaultValue: 85
                        }
                    }

                    // Wind
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(2)
                        RowLayout {
                            Layout.fillWidth: true
                            PluginText {
                                text: root.t("setting_wind", "Wind")
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                color: root.theme ? root.theme.subtext0 : "#a6adc8"
                            }
                            Item { Layout.fillWidth: true }
                            PluginText {
                                text: {
                                    let v = Math.round(windSlider.effectiveValue);
                                    return (v > 0 ? "+" : "") + v + "%";
                                }
                                textFormat: Text.PlainText
                                font.pixelSize: root.s(11)
                                font.weight: Font.DemiBold
                            }
                        }
                        PluginSlider {
                            id: windSlider
                            Layout.fillWidth: true
                            plugin: root.plugin
                            settingKey: "wind"
                            from: -100
                            to: 100
                            stepSize: 5
                            defaultValue: 15
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Quick feature toggles strip (Theme Tint · Desktop Only · Battery Saver)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.s(6)

                        Repeater {
                            model: [
                                { key: "themeTint", icon: "󰏘", label: root.t("chip_theme", "Theme colors") },
                                { key: "desktopOnly", icon: "󰍹", label: root.t("chip_desktop", "Desktop only") },
                                { key: "batterySaver", icon: "󰂄", label: root.t("chip_battery", "Eco") }
                            ]

                            delegate: Rectangle {
                                id: toggleChip
                                required property var modelData
                                readonly property bool permitted: {
                                    if (!root.svc) return false;
                                    if (modelData.key === "desktopOnly") return root.svc.hasCompositorPerm;
                                    if (modelData.key === "batterySaver") return root.svc.hasSystemPerm;
                                    return true;
                                }
                                readonly property bool active: {
                                    if (!permitted || !root.svc) return false;
                                    if (modelData.key === "themeTint") return root.svc.themeTint;
                                    if (modelData.key === "desktopOnly") return root.svc.desktopOnly;
                                    return root.svc.batterySaver;
                                }

                                Layout.fillWidth: true
                                Layout.preferredHeight: root.s(28)
                                radius: root.theme ? root.theme.borderRadius : 8
                                opacity: permitted ? 1.0 : 0.42
                                scale: (permitted && chipMouse.pressed) ? 0.94 : ((permitted && chipHover.hovered) ? 1.03 : 1.0)
                                color: {
                                    if (toggleChipGlass.active) return "transparent";
                                    if (!root.theme) return active ? "#cba6f7" : "#313244";
                                    if (active) return root.chipBg(Qt.tint(root.theme.surface1, Qt.alpha(root.theme.mauve, 0.28)));
                                    if (permitted && chipHover.hovered) return root.chipBg(root.theme.surface2);
                                    return root.chipBg(root.theme.surface1);
                                }

                                GlassFill {
                                    id: toggleChipGlass
                                    z: -1
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: {
                                        if (!root.theme) return "#313244";
                                        if (toggleChip.active) return Qt.tint(root.theme.surface1, Qt.alpha(root.theme.mauve, 0.34));
                                        if (toggleChip.permitted && chipHover.hovered) return root.theme.surface2;
                                        return root.theme.surface1;
                                    }
                                    tintAmount: toggleChip.active ? 0.34 : (chipHover.hovered ? 0.30 : 0.22)
                                }

                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                HoverHandler { id: chipHover; enabled: toggleChip.permitted }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: root.s(4)

                                    PluginIcon {
                                        text: toggleChip.permitted ? toggleChip.modelData.icon : "󰌾"
                                        font.pixelSize: root.s(12)
                                        color: toggleChip.active
                                            ? (root.theme ? root.theme.mauve : "#cba6f7")
                                            : (root.theme ? root.theme.subtext0 : "#a6adc8")
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                    }

                                    PluginText {
                                        text: toggleChip.modelData.label
                                        textFormat: Text.PlainText
                                        font.pixelSize: root.s(10.5)
                                        font.weight: toggleChip.active ? Font.DemiBold : Font.Medium
                                        color: toggleChip.active
                                            ? (root.theme ? root.theme.mauve : "#cba6f7")
                                            : (toggleChip.permitted
                                                ? (root.theme ? root.theme.text : "#cdd6f4")
                                                : (root.theme ? root.theme.subtext0 : "#a6adc8"))
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                    }
                                }

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent
                                    enabled: toggleChip.permitted
                                    cursorShape: toggleChip.permitted ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                    onClicked: {
                                        if (root.svc && toggleChip.permitted) {
                                            root.svc.setOption(toggleChip.modelData.key, !toggleChip.active);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
