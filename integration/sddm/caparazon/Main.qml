/*
    Tema SDDM de Caparazon Shell: login con la misma cara que la
    pantalla de bloqueo, sin musica (antes del login no hay sesion).

    Estilo persistente: SDDM corre como usuario sddm y no lee el home
    del usuario. La shell escribe state.json (estilo + paleta) y
    background.jpg (fondo reducido) DENTRO de esta carpeta del tema,
    que el instalador deja escribible por el usuario (grupo compartido).
    Asi, si en la shell estas en Cristal, al reiniciar SDDM amanece en
    Cristal. Sin state.json se usan colores de reserva.
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Effects

import "Phrases.js" as Phrases

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: surface

    property color accent: "#b04df0"
    property color surface: "#14101c"
    property color surfaceHigh: "#241b33"
    property color fg: "#f4f0fa"
    property color fgDim: "#b9aed0"
    property string styleName: ""
    readonly property string styleFamily: {
        const glass = ["liquid-glass","vidrio-mamba","cristal-anime",
            "mamba-anime","neon"];
        const opaque = ["comic","tinta-mamba","pixel","pixel-mamba",
            "acuarela","acuarela-mamba","tela","tela-mamba","nebulosa",
            "nebulosa-mamba","nevada","nevada-mamba","crt"];
        if (glass.indexOf(styleName) >= 0) return "glass";
        if (opaque.indexOf(styleName) >= 0) return "opaque";
        return "plain";
    }

    function mixWhite(c, k) {
        return Qt.rgba(c.r + (1 - c.r) * k, c.g + (1 - c.g) * k,
            c.b + (1 - c.b) * k, 1);
    }

    Component.onCompleted: {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("state.json"));
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || !xhr.responseText)
                return;
            try {
                const p = JSON.parse(xhr.responseText);
                root.styleName = p.style || "";
                const pal = p.palette || {};
                if (pal.surface) root.surface = pal.surface;
                if (pal.surfaceContainerHigh)
                    root.surfaceHigh = pal.surfaceContainerHigh;
                if (pal.fgSurface) root.fg = pal.fgSurface;
                if (pal.fgSurfaceVariant) root.fgDim = pal.fgSurfaceVariant;
                const base = pal.secondary || pal.primary;
                if (base) root.accent = root.mixWhite(Qt.color(base), 0.38);
            } catch (e) {}
        };
        xhr.send();
        passwordField.forceActiveFocus();
    }

    // ── Reloj y frase ───────────────────────────────────────────────
    property date now: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
    readonly property string hourText: { const h = now.getHours() % 12 === 0 ? 12 : now.getHours() % 12; return (h < 10 ? "0" : "") + h; }
    readonly property string minuteText: Qt.formatTime(now, "mm")
    readonly property string dateText: {
        const days = ["DOMINGO","LUNES","MARTES","MIÉRCOLES","JUEVES",
            "VIERNES","SÁBADO"];
        const months = ["ENE","FEB","MAR","ABR","MAY","JUN","JUL","AGO",
            "SEP","OCT","NOV","DIC"];
        return days[now.getDay()] + " · " + now.getDate() + " "
            + months[now.getMonth()] + " " + now.getFullYear();
    }
    readonly property var phrase: Phrases.phraseFor(now)

    property int sessionIndex: sessionModel.lastIndex
    property string errorText: ""

    Connections {
        target: sddm
        function onLoginFailed() {
            root.errorText = "Contraseña incorrecta";
            passwordField.text = "";
            passwordField.forceActiveFocus();
            shake.start();
        }
        function onLoginSucceeded() { root.errorText = ""; }
    }

    function doLogin() {
        const user = userList.currentItem
            ? userList.currentItem.userName : userModel.lastUser;
        sddm.login(user, passwordField.text, root.sessionIndex);
    }

    // ── Fondo difuminado ────────────────────────────────────────────
    Image {
        id: bg
        anchors.fill: parent
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: bg
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        saturation: 0.25
        opacity: 0.8
    }
    Rectangle {
        anchors.fill: parent
        color: root.surface
        opacity: 0.35
    }

    // ── Reloj apilado a la izquierda ────────────────────────────────
    Column {
        anchors {
            left: parent.left
            leftMargin: parent.width * 0.07
            verticalCenter: parent.verticalCenter
        }
        spacing: 2
        Text {
            text: root.hourText
            color: "#ffffff"
            font.pixelSize: root.height * 0.24
            font.weight: Font.Bold
            lineHeight: 0.9
        }
        Text {
            text: root.minuteText
            color: root.accent
            font.pixelSize: root.height * 0.24
            font.weight: Font.Bold
            lineHeight: 0.9
        }
        Text {
            text: root.dateText
            color: root.fg
            font.pixelSize: 20
            font.letterSpacing: 3
            topPadding: 18
        }
        Text {
            width: root.width * 0.34
            wrapMode: Text.WordWrap
            text: "«" + root.phrase.quote + "» — " + root.phrase.character
            color: root.fgDim
            font.pixelSize: 16
            font.italic: true
            topPadding: 10
        }
    }

    // ── Tarjeta de acceso a la derecha ──────────────────────────────
    Rectangle {
        id: card
        width: 400
        height: cardColumn.implicitHeight + 56
        anchors {
            right: parent.right
            rightMargin: parent.width * 0.07
            verticalCenter: parent.verticalCenter
        }
        radius: root.styleFamily === "opaque" ? 18 : 28
        color: Qt.rgba(root.surfaceHigh.r, root.surfaceHigh.g,
            root.surfaceHigh.b,
            root.styleFamily === "glass" ? 0.45
            : root.styleFamily === "opaque" ? 0.97 : 0.92)
        border.color: root.accent
        border.width: root.styleFamily === "opaque" ? 3 : 1

        // Sombra dura desplazada en estilos opacos.
        Rectangle {
            z: -1
            visible: root.styleFamily === "opaque"
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.topMargin: 8
            radius: parent.radius
            color: "#000000"
            opacity: 0.55
        }
        // Brillo superior en cristal.
        Rectangle {
            visible: root.styleFamily === "glass"
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 18
            }
            height: 1
            color: "#ffffff"
            opacity: 0.5
        }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: card; property: "x";
                from: card.x; to: card.x - 10; duration: 50 }
            NumberAnimation { target: card; property: "x";
                to: card.x + 10; duration: 100 }
            NumberAnimation { target: card; property: "x";
                to: card.x; duration: 50 }
        }

        ColumnLayout {
            id: cardColumn
            anchors {
                fill: parent
                margins: 28
            }
            spacing: 12

            // Selector de usuario (si hay mas de uno, se puede cambiar).
            ListView {
                id: userList
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: count * 96
                Layout.preferredHeight: 118
                orientation: ListView.Horizontal
                model: userModel
                currentIndex: userModel.lastIndex
                delegate: Column {
                    required property string name
                    required property string realName
                    required property string icon
                    readonly property string userName: name
                    width: 96
                    spacing: 8
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 76
                        height: 76
                        radius: 38
                        color: root.surface
                        border.color: root.accent
                        border.width: ListView.isCurrentItem ? 3 : 1
                        Image {
                            anchors.fill: parent
                            anchors.margins: 3
                            source: icon
                            fillMode: Image.PreserveAspectCrop
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: avatarMask
                            }
                        }
                        Item {
                            id: avatarMask
                            anchors.fill: parent
                            anchors.margins: 3
                            visible: false
                            layer.enabled: true
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "#fff"
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !icon
                            text: (realName || name).charAt(0).toUpperCase()
                            color: root.fg
                            font.pixelSize: 30
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: userList.currentIndex = index
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: realName || name
                        color: root.fg
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Escribe tu contraseña"
                color: root.fgDim
                font.pixelSize: 14
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                QQC2.TextField {
                    id: passwordField
                    Layout.fillWidth: true
                    echoMode: showPassword.checked
                        ? TextInput.Normal : TextInput.Password
                    placeholderText: "Contraseña"
                    color: root.fg
                    placeholderTextColor: root.fgDim
                    font.pixelSize: 16
                    background: Rectangle {
                        radius: 22
                        color: Qt.rgba(root.surface.r, root.surface.g,
                            root.surface.b, 0.75)
                        border.color: root.accent
                        border.width: 1
                    }
                    onAccepted: root.doLogin()
                }
                Rectangle {
                    width: 46
                    height: 46
                    radius: 23
                    color: root.accent
                    Text {
                        anchors.centerIn: parent
                        text: "→"
                        color: "#ffffff"
                        font.pixelSize: 22
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.doLogin()
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: root.errorText !== ""
                text: root.errorText
                color: "#ff6b6b"
                font.pixelSize: 14
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 10
                QQC2.CheckBox {
                    id: showPassword
                    text: "Mostrar"
                    contentItem: Text {
                        text: showPassword.text
                        color: root.fgDim
                        font.pixelSize: 13
                        leftPadding: showPassword.indicator.width + 6
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                QQC2.ComboBox {
                    id: sessionBox
                    model: sessionModel
                    textRole: "name"
                    currentIndex: sessionModel.lastIndex
                    onCurrentIndexChanged: root.sessionIndex = currentIndex
                    font.pixelSize: 13
                }
                Text {
                    visible: keyboard.layouts.length > 1
                    text: keyboard.layouts[keyboard.currentLayout]
                        ? keyboard.layouts[keyboard.currentLayout].shortName
                            .toUpperCase() : ""
                    color: root.fgDim
                    font.pixelSize: 13
                    MouseArea {
                        anchors.fill: parent
                        onClicked: keyboard.currentLayout =
                            (keyboard.currentLayout + 1)
                            % keyboard.layouts.length
                    }
                }
            }
        }
    }

    // ── Energia abajo a la derecha ──────────────────────────────────
    Row {
        anchors {
            right: parent.right
            rightMargin: 36
            bottom: parent.bottom
            bottomMargin: 28
        }
        spacing: 12

        component PowerButton: Rectangle {
            required property string glyph
            required property bool available
            signal activated()
            visible: available
            width: 46
            height: 46
            radius: 23
            color: Qt.rgba(root.surfaceHigh.r, root.surfaceHigh.g,
                root.surfaceHigh.b, 0.7)
            border.color: root.accent
            border.width: 1
            Text {
                anchors.centerIn: parent
                text: glyph
                color: root.fg
                font.pixelSize: 18
            }
            MouseArea {
                anchors.fill: parent
                onClicked: parent.activated()
            }
        }

        PowerButton {
            glyph: "⏾"
            available: sddm.canSuspend
            onActivated: sddm.suspend()
        }
        PowerButton {
            glyph: "↻"
            available: sddm.canReboot
            onActivated: sddm.reboot()
        }
        PowerButton {
            glyph: "⏻"
            available: sddm.canPowerOff
            onActivated: sddm.powerOff()
        }
    }
}
