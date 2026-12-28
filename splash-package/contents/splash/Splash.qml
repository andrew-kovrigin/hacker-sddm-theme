import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasma5support as P5Support
import "wallpaper.js" as Wallpaper

/*
 * KSplash — exact same live wallpaper scene as the desktop wallpaper and SDDM,
 * with the animated Parrot boot indicator centred in the corridor between panels.
 */
Rectangle {
    id: root
    color: "#020604"

    readonly property string displayFont: "Inter Display, Inter, Noto Sans, sans-serif"
    readonly property string uiFont: "Inter, Noto Sans, sans-serif"
    readonly property string monoFont: "Hack, Liberation Mono, monospace"
    readonly property color surface: "#0C1712"
    readonly property color pine: "#1C3A2B"
    readonly property color sage: "#8AA897"
    readonly property color phosphor: "#6CF2A8"
    readonly property color ink: "#E6F5EC"

    property var wpState: Wallpaper.init(width, height)

    function localFileUrl(rel) {
        var u = Qt.resolvedUrl(rel).toString();
        if (u.indexOf("file://") === 0) u = u.substring(7);
        return decodeURIComponent(u);
    }
    property string procCmd: "bash " + localFileUrl("code/procs.sh")
    property string sysCmd: "bash " + localFileUrl("code/sysinfo.sh")
    property int refreshTick: 0

    P5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            var stdout = (data["stdout"] || "").trim();
            if (!stdout) stdout = (data["stderr"] || "").trim();
            if (!stdout) stdout = "[no data]";
            var lines = stdout.split("\n").filter(function(l){ return l.trim().length > 0; }).slice(0, 8);
            if (sourceName.indexOf("procs.sh") !== -1) {
                root.wpState.procLines = lines;
            } else if (sourceName.indexOf("sysinfo.sh") !== -1) {
                root.wpState.sysLines = lines;
            }
            disconnectSource(sourceName);
        }
    }

    function refreshData() {
        refreshTick = (refreshTick + 1) % 3;
        execSource.connectSource(sysCmd);
        if (refreshTick === 0) execSource.connectSource(procCmd);
    }

    Timer {
        interval: 15000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: refreshData()
    }

    Timer {
        interval: 600
        running: true
        repeat: false
        onTriggered: execSource.connectSource(procCmd)
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: false
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        property bool primed: false

        onWidthChanged: { primed = false; Wallpaper.resetScene(width, height, root.wpState); requestPaint(); }
        onHeightChanged: { primed = false; Wallpaper.resetScene(width, height, root.wpState); requestPaint(); }
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            if (!primed) {
                ctx.fillStyle = "#020604";
                ctx.fillRect(0, 0, width, height);
                primed = true;
            }
            Wallpaper.paint(ctx, width, height, root.wpState);
        }

        Timer {
            interval: 33
            running: root.visible
            repeat: true
            onTriggered: {
                root.wpState.t = Date.now();
                Wallpaper.tick(width, height, root.wpState, Date.now());
                canvas.requestPaint();
            }
        }
    }

    Component.onCompleted: contentEntrance.start()

    // ---- Centred boot composition (between the left/right live panels) ----
    Column {
        id: content
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -12
        width: Math.min(360, root.width * 0.36)
        spacing: 0
        scale: Math.min(1, (root.height - 32) / Math.max(1, content.implicitHeight))
        opacity: 0

        Item {
            width: parent.width
            height: Math.min(260, root.height * 0.30)
            AnimatedImage {
                id: parrot
                anchors.centerIn: parent
                width: Math.min(240, parent.height, parent.width * 0.72)
                height: width
                source: "images/parrot-green.png"
                playing: true
                cache: false
            }
        }

        Item { width: 1; height: 28 }

        Text {
            width: parent.width
            text: "Command core"
            color: root.ink
            font.family: root.displayFont
            font.weight: Font.Light
            font.pixelSize: 40
            font.letterSpacing: -1
            horizontalAlignment: Text.AlignHCenter
            style: Text.Outline
            styleColor: "#020604"
        }

        Item { width: 1; height: 12 }

        Text {
            width: parent.width
            text: "Starting Parrot Security"
            color: root.sage
            font.family: root.uiFont
            font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter
            style: Text.Outline
            styleColor: "#020604"
        }

        Item { width: 1; height: 48 }

        Rectangle {
            id: progressTrack
            x: (parent.width - width) / 2
            width: Math.min(320, parent.width)
            height: 2
            color: root.pine
            Rectangle {
                id: progress
                height: progressTrack.height
                color: root.phosphor
                width: 0
                PropertyAnimation on width {
                    from: 0
                    to: progressTrack.width
                    duration: 6000
                    loops: Animation.Infinite
                    running: true
                }
            }
        }

        Item { width: 1; height: 16 }

        Text {
            width: parent.width
            text: "Initialising workspace"
            color: root.sage
            font.family: root.uiFont
            font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
            style: Text.Outline
            styleColor: "#020604"
        }
    }

    SequentialAnimation {
        id: contentEntrance
        PropertyAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
    }
}
