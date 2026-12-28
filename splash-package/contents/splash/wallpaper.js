/*
 * Hacker Matrix wallpaper — exact scene port of the active Plasma wallpaper:
 *   ~/.local/share/plasma/wallpapers/org.local.hackermatrix/contents/ui/main.qml
 *
 * Shared by SDDM Main.qml, KSplash Splash.qml and browser preview wallpaper.html.
 * Plain ES5 so QML's JS engine and browsers run the exact same drawing code.
 * No fake telemetry strings, no clean-zone masking, no stars/scan-pulse overlays:
 * callers supply live procLines/sysLines from code/procs.sh and code/sysinfo.sh.
 */
var glyphs = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン0123456789ABCDEF<>[]{}()/\\|=+-_*#$%:;.,";

function rand(min, max) { return Math.random() * (max - min) + min; }
function pickGlyph() { return glyphs.charAt(Math.floor(Math.random() * glyphs.length)); }
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }

function makeLayer(W, H, baseFont, scale, alpha, speedMul, density, laneDiv) {
    var fontSize = Math.max(10, Math.round(baseFont * scale));
    var rows = Math.ceil(H / fontSize) + 2;
    var cols = [];
    // Align columns to perspective-grid-like lanes for contour integration
    var div = laneDiv || 24;
    for (var i = 0; i <= div; i++) {
        if (Math.random() > density) { cols.push(null); continue; }
        // small jitter so it doesn't look too rigid
        var jitter = (Math.random() - 0.5) * (0.35 / div);
        var xNorm = ((i / div) - 0.5) + jitter; // -0.5..0.5
        var len = Math.floor(rand(8, Math.max(12, rows * 0.65)));
        var chars = [];
        var total = rows + len + 20;
        for (var j = 0; j < total; j++) chars.push(pickGlyph());
        // Single source: always start above the screen
        cols.push({ xNorm: xNorm, y: rand(-rows - len, -2), speed: rand(0.14, 0.40) * speedMul, length: len, chars: chars });
    }
    return { cols: cols, alpha: alpha, speedMul: speedMul, fontSize: fontSize, rows: rows };
}

function resetScene(W, H, state) {
    var baseFont = Math.max(14, Math.min(20, Math.round(W / 100)));
    state.baseFont = baseFont;
    // 4 depth layers, aligned to grid contours (smooth + deep)
    state.layers = [
        makeLayer(W, H, baseFont, 0.70, 0.10, 0.34, 0.42, 20), // far
        makeLayer(W, H, baseFont, 0.88, 0.18, 0.58, 0.46, 20),  // mid-far
        makeLayer(W, H, baseFont, 1.06, 0.30, 0.90, 0.42, 30),  // mid
        makeLayer(W, H, baseFont, 1.30, 0.46, 1.18, 0.28, 20)   // near
    ];
}

function init(W, H) {
    var state = {
        layers: [],
        t: 0,
        lastUpdate: 0,
        procLines: ["[loading process snapshot...]"],
        sysLines: ["[loading telemetry...]"]
    };
    resetScene(W, H, state);
    return state;
}

// Exact physics step from the wallpaper Canvas.tick()
function tick(W, H, state, now) {
    if (!state.layers || state.layers.length === 0) resetScene(W, H, state);
    var dt = now - state.lastUpdate; if (dt < 0) dt = 16; if (dt > 60) dt = 60;
    state.lastUpdate = now;
    var step = dt / 16.67;
    for (var li = 0; li < state.layers.length; li++) {
        var layer = state.layers[li];
        // less mutation for smoother/cheaper frames
        var mutateChance = 0.006;
        for (var i = 0; i < layer.cols.length; i++) {
            var col = layer.cols[i];
            if (!col) continue;
            if (Math.random() < mutateChance) col.chars[Math.floor(Math.random() * col.chars.length)] = pickGlyph();
            col.y += col.speed * step;
            if ((col.y - col.length) * layer.fontSize > H) {
                col.y = rand(-layer.rows * 0.5, -2);
                col.speed = rand(0.14, 0.46) * layer.speedMul;
            }
        }
    }
}

function trimLine(s, maxLen) {
    if (!s) return "";
    s = s.replace(/\s+/g, " ").trim();
    if (s.length > maxLen) return s.substring(0, maxLen - 1) + "…";
    return s;
}

function drawPanel(ctx, x, y, w, h, skew, title, lines, maxChars) {
    ctx.save();
    // Panel background
    ctx.beginPath();
    ctx.moveTo(x + skew, y); ctx.lineTo(x + w + skew, y); ctx.lineTo(x + w, y + h); ctx.lineTo(x, y + h); ctx.closePath();
    ctx.fillStyle = "rgba(0,18,10,0.38)";
    ctx.fill();
    ctx.strokeStyle = "rgba(0,255,120,0.18)";
    ctx.lineWidth = 1;
    ctx.stroke();

    // Header separator (fixed inside panel)
    ctx.beginPath();
    ctx.moveTo(x + skew + 10, y + 24);
    ctx.lineTo(x + w + skew - 10, y + 24);
    ctx.strokeStyle = "rgba(0,255,120,0.10)";
    ctx.stroke();

    // Clip to panel
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(x + skew, y); ctx.lineTo(x + w + skew, y); ctx.lineTo(x + w, y + h); ctx.lineTo(x, y + h); ctx.closePath();
    ctx.clip();

    ctx.font = "11px monospace";
    ctx.textBaseline = "top";
    ctx.textAlign = "left";
    ctx.fillStyle = "rgba(140,255,190,0.75)";
    ctx.fillText(title, x + skew + 12, y + 7);

    // Draw lines with a stable left margin (no skew drift per row)
    var textX = x + 14; // fixed margin from panel left edge
    var maxY = y + h - 14;
    var yy = y + 32;
    var limit = Math.min(lines.length, 9);
    for (var i = 0; i < limit; i++) {
        if (yy > maxY) break;
        var line = trimLine(lines[i], maxChars || 44);
        if (i === 0 && title.indexOf("PROCESSES") >= 0) ctx.fillStyle = "rgba(130,255,180,0.50)";
        else if (line.indexOf("WARN") >= 0) ctx.fillStyle = "rgba(255,190,120,0.70)";
        else ctx.fillStyle = "rgba(90,220,140," + (0.62 - i * 0.035).toFixed(3) + ")";
        ctx.fillText(line, textX, yy);
        yy += 15;
    }
    ctx.restore();

    // Corner accents
    ctx.strokeStyle = "rgba(120,255,180,0.30)";
    ctx.beginPath();
    ctx.moveTo(x + skew, y + 10); ctx.lineTo(x + skew, y); ctx.lineTo(x + skew + 10, y);
    ctx.moveTo(x + w + skew - 10, y); ctx.lineTo(x + w + skew, y); ctx.lineTo(x + w + skew, y + 10);
    ctx.moveTo(x, y + h - 10); ctx.lineTo(x, y + h); ctx.lineTo(x + 10, y + h);
    ctx.moveTo(x + w - 10, y + h); ctx.lineTo(x + w, y + h); ctx.lineTo(x + w, y + h - 10);
    ctx.stroke();
    ctx.restore();
}

// Exact onPaint frame from the wallpaper: trail fade, 4-layer smooth rain, live panels.
function paint(ctx, W, H, state) {
    ctx.textAlign = "left";
    ctx.textBaseline = "top";

    // Fade frame
    ctx.fillStyle = "rgba(2,6,4,0.18)";
    ctx.fillRect(0, 0, W, H);

    // Multi-layer falling matrix rain (full screen, only top -> bottom)
    for (var li = 0; li < state.layers.length; li++) {
        var layer = state.layers[li];
        ctx.font = layer.fontSize + "px monospace";
        ctx.textBaseline = "top";

        var depth = (state.layers.length <= 1) ? 1 : (li / (state.layers.length - 1)); // 0 far .. 1 near
        var driftX = (Math.sin(state.t * 0.00025) * W * 0.008) * (0.05 + depth * 0.20);

        for (var i = 0; i < layer.cols.length; i++) {
            var col = layer.cols[i];
            if (!col) continue;
            var headRow = Math.floor(col.y);

            // Performance balance: fewer glyphs on far layers
            var stepJ = (depth > 0.7) ? 1 : 2;
            var maxDraw = Math.floor(col.length * (0.75 + depth * 0.25));
            var frac = (col.y - headRow) * layer.fontSize; // smooth fall
            var xNorm = (col.xNorm !== undefined) ? col.xNorm : ((i / Math.max(1, layer.cols.length - 1)) - 0.5);
            var x = (xNorm + 0.5) * W + driftX;

            for (var j = 0; j < maxDraw; j += stepJ) {
                var row = headRow - j;
                if (row < -2 || row > layer.rows) continue;
                var charIndex = (row + col.chars.length * 10) % col.chars.length;
                var ch = col.chars[charIndex];
                var y = row * layer.fontSize + frac;
                if (y < -layer.fontSize || y > H + layer.fontSize) continue;

                if (j === 0) {
                    ctx.fillStyle = "rgba(200,255,225," + Math.min(0.92, layer.alpha + 0.40).toFixed(3) + ")";
                } else if (j < 4) {
                    ctx.fillStyle = "rgba(100,240,160," + Math.min(0.72, layer.alpha + 0.16).toFixed(3) + ")";
                } else {
                    var tail = 1 - (j / Math.max(1, maxDraw));
                    var alpha = Math.max(0.03, layer.alpha * tail * 0.62);
                    ctx.fillStyle = "rgba(0,150,75," + alpha.toFixed(3) + ")";
                }
                ctx.fillText(ch, x, y);
            }
        }
    }

    // Panels with REAL data (updated slowly by the caller)
    var base = Math.min(W, H);
    var pw = clamp(base * 0.30, 280, 430);
    var ph = 182;
    var leftX = W * 0.05;
    var rightX = W - pw - W * 0.05;
    var rightY = H * 0.18;
    if (rightX < leftX + pw + 40) rightY = H * 0.42;
    drawPanel(ctx, leftX, H * 0.16, pw, ph, 16, "PROCESS SNAPSHOT / TOP CPU", state.procLines, 50);
    drawPanel(ctx, rightX, rightY, pw, ph, -16, "SYSTEM TELEMETRY / LIVE", state.sysLines, 46);
}
