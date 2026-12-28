import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15 as QQC2
import org.kde.plasma.plasma5support as P5Support
import "wallpaper.js" as Wallpaper

/*
 * SDDM login theme — live wallpaper scene 1:1 with the desktop wallpaper
 * (org.local.hackermatrix / main.qml):
 * - 4 depth layers, smooth fractional fall, lane-aligned columns, exact colours;
 * - real PROCESS SNAPSHOT / TOP CPU and SYSTEM TELEMETRY / LIVE panels fed by
 *   bundled code/procs.sh and code/sysinfo.sh through P5Support.DataSource;
 * - the sign-in console sits centred in the clear corridor between the two
 *   side panels — no opaque clean zone covering the rain.
 */
Item {
    id: root
    width: 1600
    height: 900

    readonly property string displayFont: "Inter Display, Inter, Noto Sans, sans-serif"
    readonly property string uiFont: "Inter, Noto Sans, sans-serif"
    readonly property string monoFont: "Hack, Liberation Mono, monospace"

    readonly property color surface: "#0C1712"
    readonly property color pine: "#1C3A2B"
    readonly property color sage: "#8AA897"
    readonly property color phosphor: "#6CF2A8"
    readonly property color rain: "#3BD98A"
    readonly property color amber: "#E7A85B"
    readonly property color ink: "#E6F5EC"

    property bool authenticating: false
    property int authDots: 0
    property string errorText: ""
    readonly property bool failed: errorText !== ""
    property string selectedUser: userModel.lastUser ? userModel.lastUser : ""
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0

    // ---- Live wallpaper state + real data (same cadence as the desktop wallpaper) ----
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
        // Identical to wallpaper main.qml: telemetry every 15s, processes on every 3rd tick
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

    // On a login screen the user may sign in within seconds — load TOP CPU right away
    // (slightly delayed past first paint) instead of waiting 30s for refreshTick==0.
    Timer {
        interval: 600
        running: true
        repeat: false
        onTriggered: execSource.connectSource(procCmd)
    }

    readonly property real panelW: Math.max(280, Math.min(430, Math.min(width, height) * 0.30))
    readonly property real corridorW: Math.max(220, width * 0.9 - 2 * panelW - 64)

    Rectangle { anchors.fill: parent; color: "#020604" }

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

    // SDDM enables the Qt virtual keyboard input context; keep it closed on a desktop login
    function hideVirtualKeyboard() {
        if (Qt.inputMethod && Qt.inputMethod.visible) Qt.inputMethod.hide();
    }
    Component.onCompleted: {
        hideVirtualKeyboard();
        passField.forceActiveFocus();
        signInEntrance.start();
    }
    Connections {
        target: Qt.inputMethod
        function onVisibleChanged() { root.hideVirtualKeyboard(); }
    }

    function currentSessionName() {
        if (sessionRepeater.count === 0) return "Plasma";
        const i = Math.max(0, Math.min(sessionIndex, sessionRepeater.count - 1));
        return sessionRepeater.itemAt(i).label;
    }

    function cycleSession() {
        const n = Math.max(1, sessionRepeater.count);
        sessionIndex = (sessionIndex + 1) % n;
        passField.forceActiveFocus();
    }

    function doLogin() {
        if (authenticating) return;
        authenticating = true;
        errorText = "";
        // Move focus off the TextField before SDDM tears down the greeter (QTBUG-55460)
        signInButton.forceActiveFocus();
        sddm.login(selectedUser, passField.text, sessionIndex);
    }

    Timer {
        interval: 380
        running: root.authenticating
        repeat: true
        onTriggered: root.authDots = (root.authDots + 1) % 4
    }

    // Hidden session model accessor
    Repeater {
        id: sessionRepeater
        model: sessionModel
        delegate: Item { property string label: model.name }
    }

    // ---- Sign-in console (centred between the wallpaper side panels) ----
    Item {
        id: gateConsole
        anchors.centerIn: parent
        width: Math.min(340, root.corridorW)
        height: formColumn.height
        scale: Math.min(1, (root.height - 32) / Math.max(1, formColumn.height))
        opacity: 0

        Column {
            id: formColumn
            width: parent.width
            spacing: 0

            RowLayout {
                width: parent.width
                height: 20
                Text {
                    text: "command-core"
                    color: root.sage
                    font.family: root.monoFont
                    font.pixelSize: 12
                    font.letterSpacing: 0.6
                    style: Text.Outline
                    styleColor: "#020604"
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    Layout.preferredWidth: 6
                    Layout.preferredHeight: 6
                    radius: 3
                    color: root.failed ? root.amber : root.phosphor
                    Behavior on color { ColorAnimation { duration: 220 } }
                }
                Text {
                    text: root.failed ? "denied" : (root.authenticating ? "verifying" : "ready")
                    color: root.sage
                    font.family: root.uiFont
                    font.pixelSize: 12
                    style: Text.Outline
                    styleColor: "#020604"
                }
            }

            Item { width: 1; height: 20 }

            Text {
                id: clockTime
                text: Qt.formatDateTime(new Date(), "HH:mm")
                color: root.ink
                font.family: root.displayFont
                font.weight: Font.Light
                font.pixelSize: 60
                font.letterSpacing: -2
                height: 68
                style: Text.Outline
                styleColor: "#020604"
            }
            Text {
                id: clockDate
                text: Qt.formatDateTime(new Date(), "dddd, d MMMM")
                color: root.sage
                font.family: root.uiFont
                font.pixelSize: 14
                height: 22
                style: Text.Outline
                styleColor: "#020604"
            }

            Item { width: 1; height: 20 }
            Rectangle { width: parent.width; height: 1; color: root.pine }
            Item { width: 1; height: 20 }

            Text {
                text: "Sign in"
                color: root.ink
                font.family: root.displayFont
                font.weight: Font.Medium
                font.pixelSize: 24
                font.letterSpacing: -0.3
                height: 32
                style: Text.Outline
                styleColor: "#020604"
            }

            Row {
                width: parent.width
                spacing: root.failed ? 10 : 0
                Rectangle {
                    width: root.failed ? 3 : 0
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.amber
                    visible: root.failed
                }
                Text {
                    width: parent.width - (root.failed ? 13 : 0)
                    text: root.failed ? root.errorText : "Enter your password to unlock this workstation."
                    color: root.failed ? root.amber : root.sage
                    font.family: root.uiFont
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                    lineHeight: 1.35
                    height: Math.max(22, implicitHeight)
                    verticalAlignment: Text.AlignVCenter
                    style: Text.Outline
                    styleColor: "#020604"
                }
            }

            Item { width: 1; height: 18 }

            Text {
                text: "Account"
                color: root.sage
                font.family: root.uiFont
                font.weight: Font.Medium
                font.pixelSize: 12
                height: 18
                style: Text.Outline
                styleColor: "#020604"
            }
            Item { width: 1; height: 6 }

            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: userModel
                    delegate: Rectangle {
                        property bool selected: root.selectedUser === model.name
                        width: Math.max(88, userChipText.implicitWidth + 36)
                        height: 36
                        radius: 4
                        color: selected ? "#11271C" : root.surface
                        border.color: selected ? root.rain : root.pine
                        border.width: 1
                        Component.onCompleted: {
                            if (!root.selectedUser) root.selectedUser = model.name;
                        }
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        Text {
                            id: userChipText
                            anchors.centerIn: parent
                            text: model.name
                            color: selected ? root.ink : root.sage
                            font.family: root.uiFont
                            font.weight: Font.Medium
                            font.pixelSize: 13
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedUser = model.name;
                                errorText = "";
                                passField.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            Item { width: 1; height: 18 }

            RowLayout {
                width: parent.width
                height: 18
                Text {
                    text: "Password"
                    color: root.sage
                    font.family: root.uiFont
                    font.weight: Font.Medium
                    font.pixelSize: 12
                    style: Text.Outline
                    styleColor: "#020604"
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: passField.echoMode === TextInput.Password ? "Show" : "Hide"
                    color: root.sage
                    font.family: root.uiFont
                    font.pixelSize: 12
                    style: Text.Outline
                    styleColor: "#020604"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            passField.echoMode = passField.echoMode === TextInput.Password
                                ? TextInput.Normal : TextInput.Password;
                            passField.forceActiveFocus();
                        }
                    }
                }
            }
            Item { width: 1; height: 6 }

            QQC2.TextField {
                id: passField
                width: parent.width
                height: 44
                focus: true
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: root.ink
                font.family: root.uiFont
                font.pixelSize: 15
                leftPadding: 16
                rightPadding: 16
                selectByMouse: true
                onAccepted: root.doLogin()
                Keys.onEscapePressed: text = ""
                onTextChanged: root.errorText = ""
                onActiveFocusChanged: if (activeFocus) root.hideVirtualKeyboard()
                background: Rectangle {
                    color: root.surface
                    border.color: root.failed ? root.amber : (passField.activeFocus ? root.phosphor : root.pine)
                    border.width: (passField.activeFocus || root.failed) ? 1.5 : 1
                    radius: 4
                    Behavior on border.color { ColorAnimation { duration: 180 } }
                }
            }

            Item { width: 1; height: 18 }

            Text {
                text: "Session"
                color: root.sage
                font.family: root.uiFont
                font.weight: Font.Medium
                font.pixelSize: 12
                height: 18
                style: Text.Outline
                styleColor: "#020604"
            }
            Item { width: 1; height: 6 }

            Rectangle {
                id: sessionBox
                width: parent.width
                height: 40
                color: root.surface
                border.color: root.pine
                border.width: 1
                radius: 4
                property bool hovered: sessionMouse.containsMouse
                Behavior on border.color { ColorAnimation { duration: 160 } }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 48
                    text: root.currentSessionName()
                    color: root.ink
                    font.family: root.uiFont
                    font.pixelSize: 14
                    elide: Text.ElideRight
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⌄"
                    color: root.sage
                    font.family: root.uiFont
                    font.pixelSize: 16
                }
                MouseArea {
                    id: sessionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (sessionRepeater.count > 1) root.cycleSession();
                        else passField.forceActiveFocus();
                    }
                }
            }

            Item { width: 1; height: 20 }

            Rectangle {
                id: signInButton
                width: parent.width
                height: 46
                radius: 4
                color: signInMouse.containsMouse ? "#8AF7BC" : root.phosphor
                Behavior on color { ColorAnimation { duration: 160 } }
                Text {
                    anchors.centerIn: parent
                    text: root.authenticating ? "Signing in" + ["", ".", "..", "..."][root.authDots] : "Sign in"
                    color: "#06120C"
                    font.family: root.displayFont
                    font.weight: Font.DemiBold
                    font.pixelSize: 15
                }
                MouseArea {
                    id: signInMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.doLogin()
                }
            }

            Item { width: 1; height: 14 }

            Row {
                width: parent.width
                height: 20
                spacing: 0
                Repeater {
                    model: [
                        { label: "Suspend", action: "suspend", enabled: sddm.canSuspend },
                        { label: "Restart", action: "reboot", enabled: sddm.canReboot },
                        { label: "Power off", action: "poweroff", enabled: sddm.canPowerOff }
                    ]
                    delegate: Item {
                        width: (index === 0 ? 78 : (index === 1 ? 92 : 106))
                        height: 20
                        Rectangle {
                            visible: index > 0
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 12
                            color: root.pine
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: index > 0 ? 16 : 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: root.sage
                            opacity: modelData.enabled ? 1 : 0.45
                            font.family: root.uiFont
                            font.pixelSize: 13
                            style: Text.Outline
                            styleColor: "#020604"
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !!modelData.enabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.action === "suspend") sddm.suspend();
                                else if (modelData.action === "reboot") sddm.reboot();
                                else sddm.powerOff();
                            }
                        }
                    }
                }
            }
        }
    }

    SequentialAnimation {
        id: signInEntrance
        PropertyAnimation { target: gateConsole; property: "opacity"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.authenticating = false;
            root.errorText = "Password not recognised. Try again.";
            passField.text = "";
            passField.forceActiveFocus();
        }
        function onLoginSucceeded() {
            root.errorText = "";
            root.authenticating = true;
        }
    }
}
