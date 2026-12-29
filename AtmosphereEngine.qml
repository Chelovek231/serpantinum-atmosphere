pragma ComponentBehavior: Bound
import QtQuick
import "AtmospherePresets.js" as Presets

Item {
    id: root

    property string scene: "aurora"
    property bool stormActive: false
    property bool running: true
    property int intensity: 70
    property int speed: 100
    property real masterOpacity: 0.85
    property int wind: 15
    property var themePalette: null
    property bool mini: false

    readonly property int poolSize: mini ? 24 : 56
    readonly property int activeCount: Math.max(8, Math.min(poolSize, Math.round(poolSize * intensity / 100)))

    property string _renderedScene: ""
    property real _sceneFade: 1.0
    property real _simTime: 0.0
    property int _recoveryFrames: 0
    property var _particles: []
    property var _nodes: []
    property var _auroras: []
    property var _ripples: []
    property real _meteorTimer: 3.5
    property real _meteorProgress: -1.0
    property real _meteorStartX: 0.75
    property real _meteorStartY: 0.08
    property real _meteorAngle: 28
    property real _lightningAlpha: 0.0
    property real _lightningCooldown: 6.0
    property bool _initialized: false

    clip: true

    // Smooth master fade when enabling / pausing / hiding
    readonly property real _targetMaster: running ? Math.max(0.0, Math.min(1.0, masterOpacity)) : 0.0
    property real _currentMaster: _targetMaster
    Behavior on _currentMaster {
        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
    }

    function _paletteFor(sceneName) {
        if (Array.isArray(themePalette) && themePalette.length >= 3)
            return themePalette;
        let meta = Presets.SCENE_META[sceneName];
        return meta ? meta.swatch : ["#94e2d5", "#89b4fa", "#cba6f7"];
    }

    function _applyScene(sceneName) {
        if (width < 20 || height < 20) return;
        _renderedScene = sceneName;
        let pal = _paletteFor(sceneName);
        _particles = Presets.buildParticles(sceneName, poolSize, width, height, pal);

        // Configure aurora bands
        let showAurora = (sceneName === "aurora");
        auroraLayer.visible = showAurora;
        if (showAurora) {
            band0Color.color = Qt.alpha(pal[0], 0.24);
            band0Mid.color = Qt.alpha(pal[1], 0.14);
            band1Color.color = Qt.alpha(pal[1], 0.22);
            band1Mid.color = Qt.alpha(pal[2], 0.13);
            band2Color.color = Qt.alpha(pal[2], 0.18);
            band2Mid.color = Qt.alpha(pal[0], 0.10);
        }

        // Subtle nebula wash for cosmos
        cosmosGlow.visible = (sceneName === "cosmos");
        if (sceneName === "cosmos") {
            cosmosGlowTop.color = Qt.alpha(pal[0], 0.10);
            cosmosGlowMid.color = Qt.alpha(pal[1], 0.05);
        }

        // Configure meteor
        meteorItem.visible = false;
        _meteorProgress = -1.0;
        _meteorTimer = mini ? 1.8 : 4.0;

        // Configure rain ripples & storm flash
        let isRain = (sceneName === "rain");
        rippleLayer.visible = isRain;
        stormFlash.visible = isRain && stormActive;
        _lightningAlpha = 0.0;
        _lightningCooldown = 5.0;
        if (isRain) {
            _ripples = [];
            for (let r = 0; r < 4; r++) {
                _ripples.push({
                    x: Presets.hash01(r, 41) * width,
                    y: height * (0.86 + Presets.hash01(r, 42) * 0.11),
                    phase: r * 0.25,
                    color: pal[r % pal.length]
                });
            }
        }

        // Refresh cached node handles directly from the Repeater (zero spurious signals)
        let cachedNodes = [];
        for (let n = 0; n < particlePool.count; n++) {
            cachedNodes.push(particlePool.itemAt(n));
        }
        _nodes = cachedNodes;

        // Skin every pre-allocated particle node in-place (zero QML allocations!)
        let count = Math.min(_nodes.length, _particles.length);
        let scaleK = mini ? 0.68 : 1.0;
        for (let i = 0; i < count; i++) {
            let p = _particles[i];
            let node = _nodes[i];
            if (!node) continue;
            let sw = Math.max(1.2, p.sizeW * scaleK);
            let sh = Math.max(1.2, p.sizeH * scaleK);
            node.bodyWidth = sw;
            node.bodyHeight = sh;
            node.bodyRadius = p.radius * scaleK;
            node.bodyColor = p.color;
            node.isStreak = (sceneName === "rain");
            node.isPetal = (sceneName === "sakura" || sceneName === "autumn");
            node.showHalo = p.halo;
            node.x = p.x;
            node.y = p.y;
            node.rotation = p.angle;
            node.opacity = p.baseOpacity;
            node.scaleXVal = 1.0;
            node.visible = (i < activeCount);
        }
        _initialized = true;
    }

    function _syncVisibilityCounts() {
        let count = _nodes.length;
        for (let i = 0; i < count; i++) {
            if (_nodes[i]) _nodes[i].visible = (i < activeCount);
        }
    }

    SequentialAnimation {
        id: sceneSwapAnim
        NumberAnimation {
            target: root
            property: "_sceneFade"
            to: 0.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        ScriptAction {
            script: root._applyScene(root.scene)
        }
        NumberAnimation {
            target: root
            property: "_sceneFade"
            to: 1.0
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    function _requestSceneUpdate() {
        if (width < 20 || height < 20) return;
        if (!_initialized || _renderedScene === "") {
            _applyScene(scene);
        } else {
            sceneSwapAnim.restart();
        }
    }

    onSceneChanged: _requestSceneUpdate()
    onThemePaletteChanged: if (_initialized) _applyScene(scene)
    onActiveCountChanged: if (_initialized) _syncVisibilityCounts()
    onStormActiveChanged: stormFlash.visible = (_renderedScene === "rain" && stormActive)
    onWidthChanged: if (width > 20 && height > 20) _applyScene(scene)
    onHeightChanged: if (width > 20 && height > 20) _applyScene(scene)

    // Single hitch-proof GPU simulation clock:
    // Clamps frameTime on any Quickshell popup-open stall so nothing ever jumps or clumps.
    FrameAnimation {
        id: simClock
        running: root.visible && root._currentMaster > 0.01 && root.width > 20 && root.height > 20 && root._initialized
        onTriggered: {
            let step = Presets.sanitizeDelta(frameTime, { frames: root._recoveryFrames });
            root._recoveryFrames = step.frames;
            let spd = Math.max(0.25, Math.min(2.0, root.speed / 100.0));
            let dt = step.dt * spd;
            root._simTime += dt;
            root._stepSimulation(dt, root._simTime);
        }
    }

    function _stepSimulation(dt, t) {
        let w = width;
        let h = height;
        if (w < 20 || h < 20) return;
        let sc = _renderedScene;
        let windNorm = wind / 100.0; // -1 .. +1
        let scaleK = mini ? 0.55 : 1.0;
        let count = Math.min(activeCount, _nodes.length, _particles.length);

        // 1. Aurora ribbon waves (pure clamped simTime — wide seamless curtains, zero visible edges)
        if (sc === "aurora") {
            let w0 = Math.sin(t * 0.24) * w * 0.06;
            let w1 = Math.cos(t * 0.19 + 1.4) * w * 0.07;
            let w2 = Math.sin(t * 0.15 + 2.7) * w * 0.05;
            auroraBand0.x = -w * 0.45 + w0;
            auroraBand0.y = -h * 0.14 + Math.sin(t * 0.31) * h * 0.035;
            auroraBand0.rotation = -5 + Math.sin(t * 0.22) * 3.0;
            auroraBand0.opacity = 0.72 + Math.sin(t * 0.37) * 0.22;

            auroraBand1.x = -w * 0.45 + w1;
            auroraBand1.y = -h * 0.06 + Math.cos(t * 0.27 + 1.0) * h * 0.04;
            auroraBand1.rotation = 4 + Math.cos(t * 0.18 + 0.8) * 3.5;
            auroraBand1.opacity = 0.68 + Math.cos(t * 0.33 + 1.2) * 0.24;

            auroraBand2.x = -w * 0.45 + w2;
            auroraBand2.y = -h * 0.16 + Math.sin(t * 0.23 + 2.2) * h * 0.03;
            auroraBand2.rotation = -2.5 + Math.sin(t * 0.25 + 2.1) * 2.5;
            auroraBand2.opacity = 0.62 + Math.sin(t * 0.29 + 2.5) * 0.24;
        }

        // 2. Shooting star in aurora / cosmos
        if (sc === "aurora" || sc === "cosmos") {
            if (_meteorProgress < 0) {
                _meteorTimer -= dt;
                if (_meteorTimer <= 0) {
                    let seed = Math.floor(t * 10);
                    _meteorStartX = 0.15 + Presets.hash01(seed, 71) * 0.70;
                    _meteorStartY = 0.05 + Presets.hash01(seed, 72) * 0.26;
                    _meteorAngle = 18 + Presets.hash01(seed, 73) * 20;
                    _meteorProgress = 0.0;
                    meteorItem.visible = true;
                }
            } else {
                _meteorProgress += dt * (mini ? 1.5 : 1.15);
                if (_meteorProgress >= 1.0) {
                    _meteorProgress = -1.0;
                    meteorItem.visible = false;
                    _meteorTimer = (mini ? 2.4 : 5.5) + Presets.hash01(Math.floor(t * 7), 77) * (mini ? 2.5 : 6.0);
                } else {
                    let dist = (mini ? 130 : 340) * _meteorProgress;
                    let rad = _meteorAngle * Math.PI / 180.0;
                    meteorItem.x = _meteorStartX * w - Math.cos(rad) * dist;
                    meteorItem.y = _meteorStartY * h + Math.sin(rad) * dist;
                    meteorItem.rotation = -_meteorAngle;
                    let fade = Math.sin(_meteorProgress * Math.PI);
                    meteorItem.opacity = fade * 0.92;
                }
            }
        }

        // 3. Rain ripples & optional distant storm glow
        if (sc === "rain") {
            for (let r = 0; r < _ripples.length && r < rippleRep.count; r++) {
                let rp = _ripples[r];
                rp.phase += dt * 1.1;
                if (rp.phase >= 1.0) {
                    rp.phase -= 1.0;
                    rp.x = Presets.hash01(Math.floor(t * 13) + r, 53) * w;
                    rp.y = h * (0.86 + Presets.hash01(Math.floor(t * 11) + r, 59) * 0.11);
                }
                let rNode = rippleRep.itemAt(r);
                if (rNode) {
                    let prog = rp.phase;
                    let rw = (mini ? 18 : 34) * (0.3 + prog * 1.1);
                    let rh = Math.max(2, rw * 0.22);
                    rNode.x = rp.x - rw * 0.5;
                    rNode.y = rp.y - rh * 0.5;
                    rNode.width = rw;
                    rNode.height = rh;
                    rNode.opacity = (1.0 - prog) * (1.0 - prog) * 0.35;
                }
            }
            if (stormActive) {
                if (_lightningAlpha > 0.005) {
                    _lightningAlpha = Math.max(0.0, _lightningAlpha - dt * 2.4);
                    stormFlash.opacity = _lightningAlpha;
                } else {
                    _lightningCooldown -= dt;
                    if (_lightningCooldown <= 0) {
                        _lightningAlpha = 0.22;
                        stormFlash.opacity = _lightningAlpha;
                        _lightningCooldown = 7.0 + Presets.hash01(Math.floor(t * 5), 89) * 11.0;
                    }
                }
            }
        }

        // 4. Particle pool update (direct scene-graph property writes)
        if (sc === "rain") {
            let windVx = windNorm * 220 * scaleK;
            let angleDeg = -Math.atan2(windVx, 650 * scaleK) * 180 / Math.PI;
            for (let i = 0; i < count; i++) {
                let p = _particles[i];
                let node = _nodes[i];
                p.y += p.vy * scaleK * dt;
                p.x += windVx * p.depth * dt;
                if (p.y > h + 40) {
                    p.y = -35 - Presets.hash01(i + Math.floor(t * 3), 11) * 40;
                    p.x = Presets.hash01(i + Math.floor(t * 7), 13) * (w + 160) - 80;
                }
                if (p.x < -80) p.x += w + 160;
                else if (p.x > w + 80) p.x -= w + 160;
                node.x = p.x;
                node.y = p.y;
                node.rotation = angleDeg;
            }
        } else if (sc === "snow") {
            let windVx = windNorm * 70 * scaleK;
            for (let i = 0; i < count; i++) {
                let p = _particles[i];
                let node = _nodes[i];
                let sway = Math.sin(t * p.freq + p.phase) * (22 * p.depth * scaleK);
                p.y += p.vy * scaleK * dt;
                p.x += (p.vx * scaleK + windVx * p.depth + sway) * dt;
                if (p.y > h + 20) {
                    p.y = -18;
                    p.x = Presets.hash01(i + Math.floor(t * 5), 17) * w;
                }
                if (p.x < -24) p.x += w + 48;
                else if (p.x > w + 24) p.x -= w + 48;
                node.x = p.x;
                node.y = p.y;
                node.opacity = p.baseOpacity * (0.85 + 0.15 * Math.sin(t * 1.4 + p.phase));
            }
        } else if (sc === "sakura" || sc === "autumn") {
            let windVx = (windNorm * 95 + (sc === "sakura" ? 18 : 10)) * scaleK;
            let swayAmp = (sc === "sakura" ? 36 : 44) * scaleK;
            for (let i = 0; i < count; i++) {
                let p = _particles[i];
                let node = _nodes[i];
                let wave = Math.sin(t * p.freq + p.phase);
                p.y += p.vy * scaleK * dt;
                p.x += (windVx * p.depth + wave * swayAmp * p.depth) * dt;
                p.angle += p.spin * dt;
                if (p.y > h + 24) {
                    p.y = -20;
                    p.x = Presets.hash01(i + Math.floor(t * 5), 23) * (w + 120) - 60;
                }
                if (p.x < -40) p.x += w + 80;
                else if (p.x > w + 40) p.x -= w + 80;
                node.x = p.x;
                node.y = p.y;
                node.rotation = p.angle;
                // Simulated 3D petal/leaf flutter via horizontal scale oscillation
                node.scaleXVal = 0.42 + 0.58 * Math.abs(Math.cos(t * (p.freq * 1.6) + p.phase));
            }
        } else if (sc === "fireflies") {
            let windVx = windNorm * 20 * scaleK;
            for (let i = 0; i < count; i++) {
                let p = _particles[i];
                let node = _nodes[i];
                let driftX = Math.sin(t * (0.45 * p.freq) + p.phase) * 26 * scaleK + windVx;
                let driftY = Math.cos(t * (0.38 * p.freq) + p.phase * 1.3) * 18 * scaleK;
                p.x += (p.vx * scaleK + driftX) * dt;
                p.y += (p.vy * scaleK + driftY) * dt;
                if (p.x < -20) p.x += w + 40;
                else if (p.x > w + 20) p.x -= w + 40;
                if (p.y < h * 0.14) p.y = h * 0.94;
                else if (p.y > h * 0.98) p.y = h * 0.22;
                let glow = 0.5 + 0.5 * Math.sin(t * (1.2 + p.freq * 0.9) + p.phase * 2.1);
                node.x = p.x;
                node.y = p.y;
                node.opacity = p.baseOpacity * (0.12 + 0.88 * glow * glow);
            }
        } else if (sc === "aurora" || sc === "cosmos") {
            for (let i = 0; i < count; i++) {
                let p = _particles[i];
                let node = _nodes[i];
                let twinkle = 0.5 + 0.5 * Math.sin(t * (0.9 + p.freq * 1.4) + p.phase);
                node.opacity = p.baseOpacity * (0.28 + 0.72 * twinkle);
            }
        }
    }

    Item {
        id: stageWrap
        anchors.fill: parent
        opacity: root._currentMaster * root._sceneFade

        // Subtle cosmos nebula gradient wash
        Rectangle {
            id: cosmosGlow
            visible: false
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { id: cosmosGlowTop; position: 0.0; color: "#18c084fc" }
                GradientStop { id: cosmosGlowMid; position: 0.45; color: "#0c89b4fa" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Aurora borealis sweeping gradient ribbons (pure GPU — zero blur shaders)
        Item {
            id: auroraLayer
            anchors.fill: parent
            visible: false

            Rectangle {
                id: auroraBand0
                width: root.width * 1.9
                height: root.height * 0.56
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { id: band0Color; position: 0.38; color: "#3d4ade80" }
                    GradientStop { id: band0Mid; position: 0.68; color: "#2438bdf8" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Rectangle {
                id: auroraBand1
                width: root.width * 1.9
                height: root.height * 0.48
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { id: band1Color; position: 0.40; color: "#3838bdf8" }
                    GradientStop { id: band1Mid; position: 0.72; color: "#22c084fc" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Rectangle {
                id: auroraBand2
                width: root.width * 1.9
                height: root.height * 0.42
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { id: band2Color; position: 0.36; color: "#2ec084fc" }
                    GradientStop { id: band2Mid; position: 0.72; color: "#1a4ade80" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        // Distant storm horizon glow (only active during real thunderstorm weather)
        Rectangle {
            id: stormFlash
            visible: false
            anchors.fill: parent
            opacity: 0.0
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#66dbeafe" }
                GradientStop { position: 0.55; color: "#1893c5fd" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Shooting star streak (for Aurora & Cosmos)
        Rectangle {
            id: meteorItem
            visible: false
            width: root.mini ? 46 : 96
            height: root.mini ? 1.6 : 2.2
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#ffffff" }
                GradientStop { position: 0.3; color: "#cce0f2fe" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Rain ground ripples
        Item {
            id: rippleLayer
            anchors.fill: parent
            visible: false

            Repeater {
                id: rippleRep
                model: 4
                delegate: Rectangle {
                    required property int index
                    radius: height / 2
                    color: "#38bfdbfe"
                    opacity: 0.0
                }
            }
        }

        // Pre-allocated GPU particle pool (created ONCE — zero runtime allocations!)
        Repeater {
            id: particlePool
            model: root.poolSize

            delegate: Item {
                id: pNode
                required property int index

                property real bodyWidth: 4
                property real bodyHeight: 4
                property real bodyRadius: 2
                property color bodyColor: "#ffffff"
                property bool isStreak: false
                property bool isPetal: false
                property bool showHalo: false
                property real scaleXVal: 1.0

                width: bodyWidth
                height: bodyHeight
                visible: false

                transform: Scale {
                    origin.x: pNode.width * 0.5
                    origin.y: pNode.height * 0.5
                    xScale: pNode.scaleXVal
                    yScale: 1.0
                }

                // Soft concentric halo for fireflies, bokeh snow, bright stars (no blur shader!)
                Rectangle {
                    visible: pNode.showHalo
                    anchors.centerIn: parent
                    width: Math.max(pNode.bodyWidth, pNode.bodyHeight) * 3.4
                    height: width
                    radius: width * 0.5
                    color: Qt.alpha(pNode.bodyColor, 0.22)
                }

                // Rain streak with soft top-to-bottom fade
                Rectangle {
                    visible: pNode.isStreak
                    anchors.fill: parent
                    radius: pNode.bodyRadius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.72; color: Qt.alpha(pNode.bodyColor, 0.85) }
                        GradientStop { position: 1.0; color: "#ffffff" }
                    }
                }

                // Normal / petal / flake / firefly core body
                Rectangle {
                    visible: !pNode.isStreak
                    anchors.fill: parent
                    radius: pNode.bodyRadius
                    color: pNode.bodyColor

                    // Delicate bright sheen inside petals/leaves
                    Rectangle {
                        visible: pNode.isPetal
                        anchors.centerIn: parent
                        width: parent.width * 0.52
                        height: parent.height * 0.45
                        radius: height * 0.5
                        color: "#38ffffff"
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        Qt.callLater(function() {
            if (root.width > 20 && root.height > 20) {
                root._applyScene(root.scene);
            }
        });
    }
}
