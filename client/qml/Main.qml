import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

Rectangle {
    id: root
    width: 980
    height: 680
    color: "#404345"
    focus: true

    property string deviceName: "REDMI K90 Pro Max"
    property bool settingsOpen: false
    property bool mirrorError: false
    property color bg: "#404345"
    property color cardBg: "#373B3D"
    property color cardHover: "#3C4042"
    property color textMain: "#F2F2F4"
    property color textSub: "#A6A8AC"
    property color accent: "#007BFE"
    property color line: "#4B4F51"
    property string iconPath: Qt.resolvedUrl("../icon.png").toString().replace("file://", "")

    function openMirror() {
        root.mirrorError = false
        mirrorWindow.show()
        mirrorWindow.requestActivate()
        if (!backend.connected)
            backend.connectCast()
    }

    function mapPhoneX(mx, imageItem) {
        var iw = imageItem.paintedWidth
        var ox = (imageItem.width - iw) / 2
        if (iw <= 0)
            return 0
        return Math.max(0, Math.min(backend.phoneWidth - 1,
                                Math.round((mx - ox) / iw * backend.phoneWidth)))
    }

    function mapPhoneY(my, imageItem) {
        var ih = imageItem.paintedHeight
        var oy = (imageItem.height - ih) / 2
        if (ih <= 0)
            return 0
        return Math.max(0, Math.min(backend.phoneHeight - 1,
                                Math.round((my - oy) / ih * backend.phoneHeight)))
    }

    // Size the mirror window to the phone's aspect ratio so the whole frame
    // is visible and the image fills the window without letterboxing.
    function fitMirrorWindow() {
        var availW = (typeof Screen !== "undefined" ? Screen.desktopAvailableWidth : 1600)
        var availH = (typeof Screen !== "undefined" ? Screen.desktopAvailableHeight : 1000)
        if (!availW || availW < 400) availW = 1600
        if (!availH || availH < 400) availH = 1000
        var ratio = backend.phoneWidth / Math.max(1, backend.phoneHeight)
        var imgH = Math.max(420, Math.min(availH - 210, 860))
        var imgW = Math.round(imgH * ratio)
        var maxW = availW - 80
        if (imgW > maxW) {
            imgW = maxW
            imgH = Math.round(imgW / ratio)
        }
        mirrorWindow.width = imgW + 24
        mirrorWindow.height = imgH + 24 + mirrorTopBar.height
                                  + (backend.connected ? mirrorFooter.height : 0)
        mirrorWindow.x = Math.round((availW - mirrorWindow.width) / 2)
        mirrorWindow.y = Math.round((availH - mirrorWindow.height) / 2)
    }

    component AppButton: Button {
        id: b
        property color fill: "#2F3335"
        property color fg: root.textMain
        property color borderColor: "transparent"
        padding: 12
        implicitHeight: 38
        font.family: "Noto Sans CJK SC"
        font.pixelSize: 13
        font.weight: Font.DemiBold
        background: Rectangle {
            radius: 11
            color: b.down ? Qt.darker(b.fill, 1.12) : b.fill
            border.width: b.borderColor.a > 0 ? 1 : 0
            border.color: b.borderColor
        }
        contentItem: Text {
            text: b.text
            color: b.enabled ? b.fg : "#777B7E"
            font: b.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component DarkField: TextField {
        id: f
        padding: 10
        font.family: "Noto Sans CJK SC"
        font.pixelSize: 13
        color: root.textMain
        placeholderTextColor: "#787C7F"
        selectByMouse: true
        background: Rectangle {
            radius: 10
            color: "#2E3234"
            border.width: 1
            border.color: f.activeFocus ? root.accent : "#4A4E50"
        }
    }

    component FeatureCard: Rectangle {
        id: c
        signal clicked()
        property string title: ""
        property string subtitle: ""
        radius: 20
        color: root.cardBg
        Text {
            x: 24; y: 22
            text: c.title
            color: root.textMain
            font.family: "Noto Sans CJK SC"
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
        Text {
            x: 24; y: 50
            width: c.width - 48
            text: c.subtitle
            color: root.textSub
            font.family: "Noto Sans CJK SC"
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: c.color = root.cardHover
            onExited: c.color = root.cardBg
            onClicked: c.clicked()
        }
    }

    // ------------------------------------------------------------------
    // Left: device area
    // ------------------------------------------------------------------
    Item {
        id: leftPane
        x: 42
        y: 38
        width: 556
        height: 604

        Row {
            id: deviceTabs
            spacing: 18
            Text {
                text: "手机"
                color: root.textMain
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 20
                font.weight: Font.Bold
            }
            Rectangle {
                width: 34; height: 3; radius: 2
                color: root.accent
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -8
                x: 0
            }
            Text {
                text: "+ 添加平板"
                color: root.accent
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 14
                font.weight: Font.DemiBold
                MouseArea {
                    anchors.fill: parent
                    onClicked: backend.status = "平板连接将在后续版本接入"
                }
            }
        }

        Rectangle {
            id: deviceCard
            y: 48
            width: parent.width
            height: 386
            radius: 20
            color: root.cardBg

            Rectangle {
                id: phoneArt
                anchors.horizontalCenter: parent.horizontalCenter
                y: 48
                width: 92
                height: 180
                radius: 19
                border.width: 2
                border.color: "#E9EEF5"
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#D9EBFF" }
                    GradientStop { position: 0.55; color: "#8FC5FF" }
                    GradientStop { position: 1.0; color: "#3C8DEE" }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 14
                    color: "#00000000"
                    border.width: 1
                    border.color: "#66FFFFFF"
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 9
                    width: 24; height: 4; radius: 2
                    color: "#33000000"
                }
                Rectangle {
                    width: 58; height: 58; radius: 29
                    x: 17; y: 64
                    color: "#22FFFFFF"
                    border.width: 1
                    border.color: "#55FFFFFF"
                }
            }

            Text {
                id: deviceTitle
                anchors.horizontalCenter: parent.horizontalCenter
                y: 250
                text: root.deviceName + "  ⌄"
                color: root.textMain
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 27
                font.weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 286
                text: "局域网连接"
                color: root.textSub
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 13
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 326
                spacing: 12
                AppButton {
                    text: "◉  启用热点"
                    fill: "#2F3335"
                    fg: root.textSub
                    onClicked: backend.status = "热点功能暂未接入"
                }
                AppButton {
                    text: "◉  响铃查找"
                    fill: "#2F3335"
                    fg: root.textSub
                    onClicked: backend.status = "响铃查找暂未接入"
                }
            }
        }

        Rectangle {
            id: mirrorCard
            y: 452
            width: parent.width
            height: 152
            radius: 20
            color: root.cardBg

            Text {
                x: 24; y: 20
                text: "妙享桌面"
                color: root.textMain
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Text {
                x: 24; y: 48
                text: "在 Mac 上使用小米手机"
                color: root.textSub
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 12
            }

            AppButton {
                anchors.right: parent.right
                anchors.rightMargin: 22
                y: 18
                width: 108
                text: backend.busy ? "连接中…" : (backend.connected ? "已开启" : "连接")
                fill: backend.connected ? "#2F3335" : root.accent
                fg: backend.connected ? root.textMain : "#FFFFFF"
                borderColor: backend.connected ? "#4A4E50" : root.accent
                enabled: !backend.busy
                onClicked: {
                    if (backend.connected) {
                        if (mirrorWindow.visible)
                            mirrorWindow.hide()
                        else
                            root.openMirror()
                    } else {
                        root.openMirror()
                    }
                }
            }

            Row {
                x: 24
                y: 88
                spacing: 12
                Repeater {
                    model: [
                        { bg: "#25D366", label: "微" },
                        { bg: "#FFD43B", label: "♪" },
                        { bg: "#111111", label: "抖" },
                        { bg: "#FB7299", label: "B" }
                    ]
                    Rectangle {
                        width: 42; height: 42; radius: 11
                        color: modelData.bg
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: "#FFFFFF"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: backend.status = "应用窗口将在后续版本接入"
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // Right: feature cards
    // ------------------------------------------------------------------
    Column {
        id: rightPane
        x: 628
        y: 38
        width: 310
        spacing: 14

        FeatureCard {
            width: parent.width
            height: 150
            title: "小米互传"
            subtitle: backend.transferText
            onClicked: backend.openTransferFolder()

            Rectangle {
                x: 24
                y: 96
                width: parent.width - 48
                height: 34
                radius: 9
                color: "#3A4043"
                Text {
                    anchors.centerIn: parent
                    text: "发送文件到手机"
                    color: "#FFFFFF"
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: parent.color = "#454B4E"
                    onExited: parent.color = "#3A4043"
                    onClicked: backend.sendFileToPhone()
                }
            }

            Text {
                x: 24
                y: 130
                text: "点击卡片打开接收目录"
                color: root.textSub
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 11
            }
        }
        FeatureCard {
            width: parent.width
            height: 150
            title: "小米云服务"
            subtitle: backend.cloudText
            onClicked: backend.refreshCloud()
        }
        FeatureCard {
            width: parent.width
            height: 190
            title: "查找设备"
            subtitle: "查看小米设备位置"
            onClicked: backend.openFindDevice()
            Rectangle {
                x: 24; y: 92
                width: parent.width - 48
                height: 60
                radius: 12
                color: "#2F3335"
                Rectangle {
                    x: 12; y: 10
                    width: 38; height: 38; radius: 9
                    color: "#E8EEF7"
                    Text {
                        anchors.centerIn: parent
                        text: "▯"
                        color: "#75808C"
                        font.pixelSize: 18
                    }
                }
                Column {
                    x: 62; y: 11
                    spacing: 3
                    Text {
                        text: root.deviceName
                        color: root.textMain
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "点此打开查找设备页面"
                        color: root.textSub
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // Settings gear + status
    // ------------------------------------------------------------------
    AppButton {
        x: root.width - 74
        y: 16
        width: 34
        height: 34
        text: "⚙"
        fill: "#00000000"
        fg: root.textSub
        onClicked: settings.open()
    }

    Row {
        x: 42
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        spacing: 8
        Rectangle {
            width: 7; height: 7; radius: 4
            color: backend.connected ? "#34C759" : "#8A8E91"
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: backend.status
            color: root.textSub
            font.family: "Noto Sans CJK SC"
            font.pixelSize: 11
            elide: Text.ElideRight
            width: 720
        }
    }

    // ------------------------------------------------------------------
    // Mirror window
    // ------------------------------------------------------------------
    Window {
        id: mirrorWindow
        width: 430
        height: 960
        visible: false
        color: "#2C2C2E"
        title: "妙享桌面"
        flags: Qt.Window

        Rectangle {
            anchors.fill: parent
            color: "#2C2C2E"

            Rectangle {
                id: mirrorTopBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 52
                color: "#252527"

                Rectangle {
                    id: closeButton
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: 14
                    color: closeArea.containsMouse ? "#3A3A3C" : "#00000000"
                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: "#D8D8DC"
                        font.pixelSize: 20
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            backend.disconnectCast()
                            mirrorWindow.hide()
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "妙享桌面"
                    color: "#EDEDF0"
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }

                Text {
                    id: fullscreenButton
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: mirrorWindow.visibility === Window.FullScreen ? "⤡" : "⛶"
                    color: fullscreenArea.containsMouse ? "#FFFFFF" : "#A8A8AD"
                    font.pixelSize: 18
                    MouseArea {
                        id: fullscreenArea
                        anchors.fill: parent
                        anchors.margins: -8
                        hoverEnabled: true
                        onClicked: {
                            if (mirrorWindow.visibility === Window.FullScreen) {
                                mirrorWindow.visibility = Window.Windowed
                                root.fitMirrorWindow()
                            } else {
                                mirrorWindow.visibility = Window.FullScreen
                            }
                        }
                    }
                }
            }

            Item {
                id: mirrorBody
                anchors.top: mirrorTopBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: mirrorFooter.top

                Image {
                    id: phoneImage
                    anchors.fill: parent
                    anchors.margins: 12
                    source: backend.hasVideo ? "image://phone/frame?" + backend.frameSeq : ""
                    cache: false
                    asynchronous: false
                    smooth: true
                    fillMode: Image.PreserveAspectFit
                    visible: backend.hasVideo

                    MouseArea {
                        id: touchArea
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        hoverEnabled: true
                        property double lastMove: 0
                        property bool dragging: false
                        property real downX: -1
                        property real downY: -1
                        property real lastX: 0
                        property real lastY: 0

                        function sendUp(x, y) {
                            if (touchArea.dragging || touchArea.downX !== -1)
                                backend.touchUp(root.mapPhoneX(x, phoneImage),
                                                root.mapPhoneY(y, phoneImage))
                            touchArea.dragging = false
                            touchArea.downX = -1
                            touchArea.downY = -1
                        }

                        onPressed: function(mouse) {
                            mirrorWindow.requestActivate()
                            lastMove = 0
                            if (mouse.button === Qt.RightButton) {
                                backend.command(1)
                            } else if (mouse.button === Qt.LeftButton) {
                                dragging = false
                                downX = mouse.x
                                downY = mouse.y
                                lastX = mouse.x
                                lastY = mouse.y
                                backend.touchDown(root.mapPhoneX(mouse.x, phoneImage),
                                                  root.mapPhoneY(mouse.y, phoneImage))
                            }
                        }
                        onPositionChanged: function(mouse) {
                            // During a move event mouse.button is NoButton;
                            // mouse.buttons carries the held buttons.
                            if (!pressed || !(mouse.buttons & Qt.LeftButton))
                                return
                            lastX = mouse.x
                            lastY = mouse.y
                            // Real touchscreens have a small touch-slop.  Without
                            // it a 1px mouse jitter turns a tap into a drag and the
                            // phone shows no tap/ripple at all.
                            if (!dragging) {
                                var dx = mouse.x - downX
                                var dy = mouse.y - downY
                                if (Math.sqrt(dx * dx + dy * dy) < 5)
                                    return
                                dragging = true
                            }
                            var now = Date.now()
                            if (now - lastMove < 16)
                                return
                            lastMove = now
                            backend.touchMove(root.mapPhoneX(mouse.x, phoneImage),
                                              root.mapPhoneY(mouse.y, phoneImage))
                        }
                        onReleased: function(mouse) {
                            if (mouse.button === Qt.LeftButton)
                                sendUp(mouse.x, mouse.y)
                        }
                        onCanceled: sendUp(lastX, lastY)
                        onExited: {
                            if (!pressed && downX !== -1)
                                sendUp(lastX, lastY)
                        }
                        onWheel: function(wheel) {
                            backend.wheel(wheel.angleDelta.y)
                            wheel.accepted = true
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 20
                    visible: !backend.hasVideo

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10
                        Repeater {
                            model: [0, 1, 2]
                            Rectangle {
                                width: 18; height: 18; radius: 9
                                color: ["#36D399", "#FF9F6B", "#9B8CFF"][index]
                                opacity: backend.busy ? 1.0 : 1.0
                                SequentialAnimation on scale {
                                    running: backend.busy
                                    loops: Animation.Infinite
                                    PauseAnimation { duration: index * 180 }
                                    NumberAnimation { to: 1.22; duration: 420; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 420; easing.type: Easing.InOutSine }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: backend.busy ? "正在连接"
                              : (root.mirrorError ? "无法连接"
                                 : (backend.connected ? "正在获取画面" : "妙享桌面"))
                        color: "#EDEDF0"
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(mirrorWindow.width - 110, 390)
                        text: backend.busy
                              ? "请确保“" + root.deviceName + "”在附近，并与本机连接相同 Wi-Fi 或热点"
                              : (backend.connected ? "连接已建立，等待手机画面…" : backend.status)
                        color: "#A7A7AD"
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }
                    AppButton {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !backend.busy && !backend.connected
                        text: "连接手机"
                        fill: root.accent
                        fg: "#FFFFFF"
                        borderColor: root.accent
                        onClicked: backend.connectCast()
                    }
                }
            }

            Rectangle {
                id: mirrorFooter
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: backend.connected ? 58 : 0
                visible: backend.connected
                color: "#252527"
                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    AppButton {
                        text: "⌂  Home"
                        enabled: backend.connected
                        fill: "#343436"
                        onClicked: backend.command(0)
                    }
                    AppButton {
                        text: "←  Back"
                        enabled: backend.connected
                        fill: "#343436"
                        onClicked: backend.command(1)
                    }
                }
            }
        }

        onClosing: function(close) {
            close.accepted = true
            backend.disconnectCast()
        }
    }

    Connections {
        target: backend
        function onConnectedChanged() {
            if (backend.connected) {
                root.mirrorError = false
                root.fitMirrorWindow()
                mirrorWindow.show()
                mirrorWindow.requestActivate()
            }
        }
        function onPhoneSizeChanged() {
            root.fitMirrorWindow()
        }
        function onBusyChanged() {
            if (backend.busy) {
                mirrorWindow.show()
                mirrorWindow.requestActivate()
            }
        }
        function onErrorOccurred(message) {
            root.mirrorError = true
            errorPopup.message = message
            errorPopup.open()
            mirrorWindow.show()
        }
    }

    // ------------------------------------------------------------------
    // Settings popup
    // ------------------------------------------------------------------
    Popup {
        id: settings
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        parent: root
        x: (root.width - width) / 2
        y: 100
        width: 430
        padding: 22
        background: Rectangle {
            radius: 18
            color: "#303234"
            border.width: 1
            border.color: "#4B4F51"
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            Text {
                text: "连接设置"
                color: root.textMain
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 17
                font.weight: Font.Bold
            }
            Text {
                Layout.fillWidth: true
                text: "妙享桌面使用真实 HyperConnect 通道；ADB 仅用于检测和修复。"
                color: root.textSub
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }

            GridLayout {
                columns: 2
                columnSpacing: 10
                rowSpacing: 8
                Layout.fillWidth: true
                Text { text: "手机 IP"; color: root.textSub; font.pixelSize: 12 }
                DarkField {
                    id: ipField
                    Layout.fillWidth: true
                    text: backend.phone
                    onEditingFinished: backend.phone = text
                }
                Text { text: "Cast 端口"; color: root.textSub; font.pixelSize: 12 }
                DarkField {
                    id: portField
                    Layout.fillWidth: true
                    text: backend.port
                    placeholderText: "留空自动检测"
                    onEditingFinished: backend.port = text
                }
            }

            CheckBox {
                text: "复用上次通道密钥"
                checked: backend.reuseKey
                onToggled: backend.reuseKey = checked
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 12
                contentItem: Text {
                    text: parent.text
                    color: root.textMain
                    font: parent.font
                    leftPadding: 26
                    verticalAlignment: Text.AlignVCenter
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                AppButton {
                    Layout.fillWidth: true
                    text: "检测端口"
                    onClicked: backend.detectPort()
                }
                AppButton {
                    Layout.fillWidth: true
                    text: "修复手机服务"
                    onClicked: backend.repair()
                }
                AppButton {
                    Layout.fillWidth: true
                    text: "完成"
                    fill: root.accent
                    fg: "#FFFFFF"
                    borderColor: root.accent
                    onClicked: settings.close()
                }
            }

            Text {
                Layout.fillWidth: true
                text: "提示：首次连接需要手机信任本机；若手机重启过服务，请在手机“妙享桌面”里重新允许。"
                color: root.textSub
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }

    // ------------------------------------------------------------------
    // Error popup
    // ------------------------------------------------------------------
    Popup {
        id: errorPopup
        property string message: ""
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape
        parent: root
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: 420
        padding: 22
        background: Rectangle {
            radius: 18
            color: "#303234"
            border.width: 1
            border.color: "#4B4F51"
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: 14
            Text {
                text: "无法连接"
                color: root.textMain
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 17
                font.weight: Font.Bold
            }
            Text {
                Layout.fillWidth: true
                text: errorPopup.message
                color: root.textSub
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }
                AppButton {
                    text: "修复并重试"
                    onClicked: {
                        errorPopup.close()
                        backend.repairAndConnect()
                    }
                }
                AppButton {
                    text: "知道了"
                    fill: root.accent
                    fg: "#FFFFFF"
                    borderColor: root.accent
                    onClicked: errorPopup.close()
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // Xiaomi account QR login (required once; no ADB)
    // ------------------------------------------------------------------
    Rectangle {
        id: loginOverlay
        anchors.fill: parent
        z: 200
        visible: !backend.loggedIn
        color: "#E6000000"

        Rectangle {
            width: 460
            height: 660
            anchors.centerIn: parent
            radius: 24
            color: "#2C2E30"
            border.width: 1
            border.color: "#4B4F51"

            Column {
                anchors.fill: parent
                anchors.margins: 28
                spacing: 14

                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 46
                    height: 46
                    source: "file://" + root.iconPath
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "登录小米账号"
                    color: root.textMain
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 22
                    font.weight: Font.Bold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    text: "请用小米账号 App 内的「扫一扫」扫描；二维码约 4 分钟有效，过期会自动刷新。"
                    color: root.textSub
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 340
                    height: 340
                    radius: 18
                    color: "#FFFFFF"

                    Image {
                        anchors.fill: parent
                        anchors.margins: 10
                        smooth: false
                        mipmap: false
                        source: backend.loginQrPath
                                ? "file://" + backend.loginQrPath + "?" + backend.loginQrSeq
                                : ""
                        cache: false
                        asynchronous: false
                        fillMode: Image.PreserveAspectFit
                    }
                    BusyIndicator {
                        anchors.centerIn: parent
                        running: backend.loginBusy && !backend.loginQrPath
                        visible: running
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: backend.loginBusy ? "等待手机扫码确认…" : "二维码未加载"
                    color: root.textSub
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 12
                }

                AppButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 190
                    text: backend.loginBusy ? "刷新二维码" : "获取登录二维码"
                    fill: root.accent
                    fg: "#FFFFFF"
                    borderColor: root.accent
                    enabled: true
                    onClicked: backend.startLogin()
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    text: "登录信息仅保存在本机，用于小米账号设备发现，不会上传到其他服务。"
                    color: "#777B7E"
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    Component.onCompleted: {
        root.forceActiveFocus()
        root.fitMirrorWindow()
        if (!backend.loggedIn)
            backend.startLogin()
    }
}
