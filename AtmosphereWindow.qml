pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.sdk

// Fullscreen click-through atmosphere canvas (one per monitor via perScreen: true).
// `import Quickshell` is used solely for `mask: Region {}` so all mouse clicks
// pass cleanly through to desktop widgets, desktop menus, and windows.
PluginWindow {
    id: root

    readonly property var svc: (plugin && plugin.main && plugin.main.atmosphereService)
        ? plugin.main.atmosphereService
        : null

    layer: svc ? svc.displayLayer : "bottom"
    keyboardFocus: false
    mask: Region {}

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    AtmosphereEngine {
        anchors.fill: parent
        scene: root.svc ? root.svc.activeScene : "aurora"
        stormActive: root.svc ? root.svc.stormActive : false
        running: root.svc ? root.svc.shouldAnimate : false
        intensity: root.svc ? root.svc.intensity : 70
        speed: root.svc ? root.svc.speed : 100
        masterOpacity: root.svc ? (root.svc.opacityPct / 100.0) : 0.85
        wind: root.svc ? root.svc.wind : 15
        themePalette: root.svc ? root.svc.themePalette : null
    }
}
