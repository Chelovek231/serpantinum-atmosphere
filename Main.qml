import QtQuick
import qs.sdk

PluginMain {
    id: root

    readonly property alias atmosphereService: svc

    AtmosphereService {
        id: svc
        plugin: root.plugin
    }

    function openControl(anchor) {
        if (plugin) plugin.popups.open("control", anchor || null);
    }

    function closeControl() {
        if (plugin) plugin.popups.close("control");
    }

    function toggleControl(anchor) {
        if (plugin) plugin.popups.toggle("control", anchor || null);
    }

    Ipc {
        function toggle() {
            root.toggleControl(null);
        }

        function open() {
            root.openControl(null);
        }

        function close() {
            root.closeControl();
        }

        function pause() {
            svc.toggleEnabled();
        }

        function next() {
            svc.cyclePreset(1);
        }

        function prev() {
            svc.cyclePreset(-1);
        }

        function preset(name: string) {
            if (typeof name === "string" && name.length > 0) {
                svc.selectPreset(name.trim().toLowerCase());
            }
        }
    }
}
