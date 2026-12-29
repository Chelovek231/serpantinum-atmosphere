.pragma library

// Pure JS preset definitions, weather resolver, and hitch-safe physics helpers.
// Kept free of Qt types so Node can unit-test all logic cleanly.

var PRESET_ORDER = ["auto", "aurora", "rain", "snow", "sakura", "autumn", "fireflies", "cosmos"];

var SCENE_META = {
    auto:      { id: "auto",      icon: "󰖐", labelKey: "preset_auto",      fallback: "Auto",      accent: "#89b4fa", swatch: ["#74c7ec", "#a6e3a1", "#cba6f7"] },
    aurora:    { id: "aurora",    icon: "󰖔", labelKey: "preset_aurora",    fallback: "Aurora",    accent: "#94e2d5", swatch: ["#4ade80", "#38bdf8", "#c084fc"] },
    rain:      { id: "rain",      icon: "󰖗", labelKey: "preset_rain",      fallback: "Rain",      accent: "#89b4fa", swatch: ["#93c5fd", "#60a5fa", "#dbeafe"] },
    snow:      { id: "snow",      icon: "󰼶", labelKey: "preset_snow",      fallback: "Snow",      accent: "#cdd6f4", swatch: ["#ffffff", "#dbeafe", "#e0f2fe"] },
    sakura:    { id: "sakura",    icon: "󰉊", labelKey: "preset_sakura",    fallback: "Sakura",    accent: "#f5c2e7", swatch: ["#fbcfe8", "#f9a8d4", "#fda4af"] },
    autumn:    { id: "autumn",    icon: "󰌪", labelKey: "preset_autumn",    fallback: "Autumn",    accent: "#fab387", swatch: ["#fb923c", "#f59e0b", "#ef4444"] },
    fireflies: { id: "fireflies", icon: "󰛨", labelKey: "preset_fireflies", fallback: "Fireflies", accent: "#f9e2af", swatch: ["#fde047", "#bef264", "#fbbf24"] },
    cosmos:    { id: "cosmos",    icon: "󰓎", labelKey: "preset_cosmos",    fallback: "Cosmos",    accent: "#cba6f7", swatch: ["#e9d5ff", "#bfdbfe", "#fef08a"] }
};

function isValidPreset(id) {
    return typeof id === "string" && SCENE_META.hasOwnProperty(id);
}

function nextPreset(current) {
    var idx = PRESET_ORDER.indexOf(current);
    return PRESET_ORDER[(idx + 1 + PRESET_ORDER.length) % PRESET_ORDER.length];
}

function prevPreset(current) {
    var idx = PRESET_ORDER.indexOf(current);
    if (idx < 0) idx = 0;
    return PRESET_ORDER[(idx - 1 + PRESET_ORDER.length) % PRESET_ORDER.length];
}

// Resolve WMO weather code + local hour/month into a concrete visual scene.
function resolveAutoScene(weatherCode, weatherReady, hour, month) {
    var h = (typeof hour === "number" && isFinite(hour)) ? hour : 12;
    var m = (typeof month === "number" && isFinite(month)) ? month : 5;
    var isNight = (h >= 20 || h < 6);
    var c = (typeof weatherCode === "number" && isFinite(weatherCode)) ? weatherCode : -1;

    if (weatherReady && c >= 0) {
        // Thunderstorm
        if (c >= 95 && c <= 99) return { scene: "rain", storm: true };
        // Rain / drizzle / showers
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return { scene: "rain", storm: false };
        // Snow
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return { scene: "snow", storm: false };
        // Fog / Mist
        if (c === 45 || c === 48) return { scene: isNight ? "fireflies" : "snow", storm: false };
        // Clear or Cloudy at night
        if (isNight) return { scene: c === 0 ? "aurora" : "cosmos", storm: false };
    }

    if (isNight) return { scene: "aurora", storm: false };

    // Daytime seasonal fallback: Mar-May sakura, Jun-Aug fireflies, Sep-Nov autumn, Dec-Feb snow
    if (m >= 2 && m <= 4) return { scene: "sakura", storm: false };
    if (m >= 5 && m <= 7) return { scene: "fireflies", storm: false };
    if (m >= 8 && m <= 10) return { scene: "autumn", storm: false };
    return { scene: "snow", storm: false };
}

// Deterministic hash in [0, 1) so particle distribution is even and never clumps.
function hash01(index, salt) {
    var x = Math.sin((index + 1) * 127.1 + (salt + 1) * 311.7) * 43758.5453123;
    return x - Math.floor(x);
}

// Clamp and smooth frame delta-time so Quickshell popup-open stalls (80-300ms)
// NEVER cause particles to teleport, clump into waves, or break phase.
function sanitizeDelta(rawFrameTime, recoveryState) {
    var raw = (typeof rawFrameTime === "number" && isFinite(rawFrameTime) && rawFrameTime > 0)
        ? rawFrameTime
        : 0.016;

    var rec = recoveryState || { frames: 0 };
    if (raw > 0.045) {
        // Stall detected (e.g. another popup compiling/opening on the GUI thread)
        rec.frames = 4;
        return { dt: 0.008, frames: rec.frames, stalled: true };
    }
    if (rec.frames > 0) {
        var nextFrames = rec.frames - 1;
        var cap = 0.010 + (4 - rec.frames) * 0.004;
        return { dt: Math.min(raw, cap), frames: nextFrames, stalled: false };
    }
    return { dt: Math.min(raw, 0.025), frames: 0, stalled: false };
}

// Build initial deterministic particle state for a fixed pool of `poolSize` slots.
function buildParticles(scene, poolSize, width, height, themeColors) {
    var w = Math.max(100, Number(width) || 1920);
    var h = Math.max(100, Number(height) || 1080);
    var palette = (Array.isArray(themeColors) && themeColors.length >= 3)
        ? themeColors
        : (SCENE_META[scene] ? SCENE_META[scene].swatch : ["#ffffff", "#dbeafe", "#cba6f7"]);

    var list = [];
    for (var i = 0; i < poolSize; i++) {
        var r0 = hash01(i, 1);
        var r1 = hash01(i, 2);
        var r2 = hash01(i, 3);
        var r3 = hash01(i, 4);
        var r4 = hash01(i, 5);
        var depth = 0.35 + r2 * 0.65; // 0.35 (far) .. 1.0 (near)
        var color = palette[i % palette.length];

        var p = {
            x: r0 * w,
            y: r1 * h,
            depth: depth,
            phase: r3 * Math.PI * 2,
            freq: 0.6 + r4 * 1.4,
            spin: (r3 - 0.5) * 90,
            angle: r4 * 360,
            sizeW: 6,
            sizeH: 6,
            radius: 3,
            vx: 0,
            vy: 40,
            baseOpacity: 0.6,
            halo: false,
            color: color,
            kind: scene
        };

        if (scene === "rain") {
            p.sizeW = 1.1 + depth * 1.1;
            p.sizeH = 14 + depth * 28;
            p.radius = p.sizeW * 0.5;
            p.vy = 420 + depth * 460;
            p.vx = 0;
            p.baseOpacity = 0.16 + depth * 0.38;
            p.halo = false;
        } else if (scene === "snow") {
            var d = 2.6 + depth * 5.8;
            p.sizeW = d;
            p.sizeH = d;
            p.radius = d * 0.5;
            p.vy = 22 + depth * 54;
            p.vx = (r4 - 0.5) * 14;
            p.baseOpacity = 0.32 + depth * 0.58;
            p.halo = depth > 0.72;
        } else if (scene === "sakura") {
            p.sizeW = 6 + depth * 7;
            p.sizeH = 3.5 + depth * 4.5;
            p.radius = p.sizeH * 0.5;
            p.vy = 28 + depth * 46;
            p.vx = 14 + depth * 24;
            p.baseOpacity = 0.45 + depth * 0.48;
            p.halo = false;
        } else if (scene === "autumn") {
            p.sizeW = 8 + depth * 8;
            p.sizeH = 4.8 + depth * 5;
            p.radius = p.sizeH * 0.45;
            p.vy = 32 + depth * 52;
            p.vx = 10 + depth * 20;
            p.baseOpacity = 0.50 + depth * 0.45;
            p.halo = false;
        } else if (scene === "fireflies") {
            var fd = 3 + depth * 4.5;
            p.sizeW = fd;
            p.sizeH = fd;
            p.radius = fd * 0.5;
            p.y = h * (0.28 + r1 * 0.68);
            p.vy = (r4 - 0.5) * 14;
            p.vx = (r3 - 0.5) * 18;
            p.baseOpacity = 0.45 + depth * 0.50;
            p.halo = true;
        } else if (scene === "aurora" || scene === "cosmos") {
            var sd = 1.4 + depth * 2.8;
            p.sizeW = sd;
            p.sizeH = sd;
            p.radius = sd * 0.5;
            p.y = (scene === "aurora") ? (r1 * h * 0.62) : (r1 * h * 0.92);
            p.vy = 0;
            p.vx = 0;
            p.baseOpacity = 0.25 + depth * 0.68;
            p.halo = depth > 0.80;
        }

        list.push(p);
    }
    return list;
}
