pragma ComponentBehavior: Bound
import QtQuick
import qs.sdk
import "AtmospherePresets.js" as Presets

Item {
    id: root
    visible: false

    property var plugin: null
    readonly property var _settings: plugin ? plugin.settings : null
    readonly property var theme: plugin ? plugin.theme : null

    function _read(key, fallback) {
        let s = _settings;
        if (s && s[key] !== undefined && s[key] !== null) return s[key];
        return plugin ? plugin.setting(key, fallback) : fallback;
    }

    function setOption(key, value) {
        if (plugin) plugin.setSetting(key, value);
    }

    readonly property bool hasWeatherPerm: !!(plugin && plugin.permissions && plugin.permissions.has("weather") && plugin.weather)
    readonly property bool hasCompositorPerm: !!(plugin && plugin.permissions && plugin.permissions.has("compositor") && plugin.compositor)
    readonly property bool hasSystemPerm: !!(plugin && plugin.permissions && plugin.permissions.has("system") && plugin.system)

    readonly property bool active: Boolean(_read("enabled", true))
    readonly property string preset: {
        let p = String(_read("preset", "auto") || "auto");
        return Presets.isValidPreset(p) ? p : "auto";
    }
    readonly property string displayLayer: String(_read("layer", "bottom") || "bottom") === "top" ? "top" : "bottom"
    readonly property int intensity: Math.max(20, Math.min(100, Number(_read("intensity", 70)) || 70))
    readonly property int speed: Math.max(30, Math.min(180, Number(_read("speed", 100)) || 100))
    readonly property int opacityPct: Math.max(20, Math.min(100, Number(_read("opacity", 85)) || 85))
    readonly property int wind: Math.max(-100, Math.min(100, Number(_read("wind", 15)) || 0))
    readonly property bool themeTint: Boolean(_read("themeTint", false))
    readonly property bool desktopOnly: Boolean(_read("desktopOnly", false))
    readonly property bool batterySaver: Boolean(_read("batterySaver", true))
    readonly property bool showBarLabel: Boolean(_read("showBarLabel", true))

    // Time-of-day ticker (updates once every 5 minutes — negligible cost)
    property int currentHour: new Date().getHours()
    property int currentMonth: new Date().getMonth()
    Timer {
        id: clockTimer
        interval: 300000
        repeat: true
        running: root.active && root.preset === "auto"
        onTriggered: {
            let now = new Date();
            root.currentHour = now.getHours();
            root.currentMonth = now.getMonth();
        }
    }

    readonly property int weatherCode: hasWeatherPerm ? Number(plugin.weather.code) : -1
    readonly property bool weatherReady: hasWeatherPerm && Boolean(plugin.weather.ready)
    readonly property string weatherCondition: hasWeatherPerm ? String(plugin.weather.condition || "") : ""
    readonly property string weatherTemp: hasWeatherPerm ? String(plugin.weather.temperature || "") : ""

    readonly property var resolvedAuto: Presets.resolveAutoScene(weatherCode, weatherReady, currentHour, currentMonth)
    readonly property string activeScene: preset === "auto" ? resolvedAuto.scene : preset
    readonly property bool stormActive: preset === "auto" && resolvedAuto.storm === true

    readonly property bool onLowBattery: {
        if (!batterySaver || !hasSystemPerm) return false;
        let bat = Number(plugin.system.battery);
        let charging = Boolean(plugin.system.charging);
        return isFinite(bat) && bat >= 0 && bat <= 25 && !charging;
    }

    readonly property bool hiddenByWindows: {
        if (!desktopOnly || !hasCompositorPerm) return false;
        let ws = plugin.compositor.activeWorkspace;
        let wins = plugin.compositor.windows || [];
        for (let i = 0; i < wins.length; i++) {
            if (wins[i] && wins[i].workspace === ws) return true;
        }
        return false;
    }

    readonly property bool shouldAnimate: active && !onLowBattery && !hiddenByWindows

    readonly property string activeIcon: {
        let meta = Presets.SCENE_META[activeScene];
        return meta ? meta.icon : "󰖐";
    }

    readonly property string pauseReason: {
        if (!active) return "disabled";
        if (onLowBattery) return "battery";
        if (hiddenByWindows) return "windows";
        return "";
    }

    readonly property var themePalette: {
        if (!themeTint || !theme) return null;
        return [
            String(theme.mauve || "#cba6f7"),
            String(theme.blue || "#89b4fa"),
            String(theme.teal || theme.peach || "#94e2d5")
        ];
    }

    function toggleEnabled() {
        setOption("enabled", !active);
    }

    function cyclePreset(delta) {
        let next = delta < 0 ? Presets.prevPreset(preset) : Presets.nextPreset(preset);
        setOption("preset", next);
    }

    function selectPreset(name) {
        if (!Presets.isValidPreset(name)) return;
        setOption("preset", name);
        if (!active) setOption("enabled", true);
    }
}
