import QtQuick
import org.kde.kirigami as Kirigami

// Pantalla de bienvenida de Caparazón Shell: sello 猫, anillo de acento
// Material 3 y una entrada sobria.  Los colores salen de Kirigami.Theme,
// alimentado por Caparazón.colors y las secciones de color de kdeglobals que
// sincroniza caparazon-kde-theme con el último wallpaper configurado.
Rectangle {
    id: root
    color: Kirigami.Theme.backgroundColor

    property int stage: 0
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color ink: Kirigami.Theme.textColor
    readonly property color muted: Kirigami.Theme.disabledTextColor

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        // Sello oscuro con el kanji 猫 (imagen vectorial del repo).
        Image {
            id: logo
            width: 132
            height: 132
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -24
            asynchronous: false
            cache: true
            smooth: true
            fillMode: Image.PreserveAspectFit
            source: "images/caparazon.svg"
            sourceSize.width: 264
            sourceSize.height: 264
        }

        // Anillo de progreso: pista fina y punto de acento que gira.
        Item {
            id: spinner
            width: 176
            height: 176
            anchors.centerIn: logo

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.28)
            }

            Rectangle {
                width: 10
                height: 10
                radius: 5
                color: root.accent
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: -5
            }

            RotationAnimator on rotation {
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                running: true
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: logo.bottom
            anchors.topMargin: 34
            text: "CAPARAZON"
            color: root.ink
            font.family: "Noto Sans Display"
            font.pixelSize: 18
            font.weight: Font.DemiBold
            font.letterSpacing: 8
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.verticalCenter
            anchors.topMargin: 128
            text: "CAPARAZON SHELL"
            color: root.accent
            font.family: "Noto Sans Display"
            font.pixelSize: 10
            font.letterSpacing: 5
        }
    }

    Rectangle {
        id: progressTrack
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 46
        width: 220
        height: 2
        radius: 1
        color: Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.25)

        Rectangle {
            width: root.stage <= 0 ? 0 : parent.width * Math.min(1, root.stage / 5)
            height: parent.height
            radius: 1
            color: root.accent

            Behavior on width {
                NumberAnimation { duration: 100; easing.type: Easing.OutQuart }
            }
        }
    }

    OpacityAnimator {
        id: introAnimation
        running: true
        target: content
        from: 0
        to: 1
        duration: 120
        easing.type: Easing.OutQuart
    }
}
