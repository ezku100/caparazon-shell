import Quickshell.Networking
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "./WifiNetworks.js" as WifiNetworks

// Menú con las redes WiFi que ve el dispositivo.
//
// Cada red es un Network/WifiNetwork de Quickshell.Networking: trae el
// nombre, la señal, la seguridad y si está conectada o guardada. Al tocar
// una red abierta o ya conocida se conecta; si está conectada, se
// desconecta. Las redes seguras nuevas despliegan un campo de contraseña
// táctil y las redes guardadas permiten olvidarlas.
Column {
    id: root

    // Las redes del dispositivo WiFi.
    property var networks: []
    // Icono de la red conectada.
    property string checkSource: ""
    // Red segura que está pidiendo contraseña y texto introducido.
    property var pendingNetwork: null
    property string pendingNetworkKey: ""
    property string passwordText: ""

    signal activated(var network)
    signal pskSubmitted(var network, string password)
    signal forgetRequested(var network)

    spacing: 4

    // WifiSecurityType.Open y Owe no piden contraseña; el resto (WPA/WPA2/
    // WPA3/WEP/EAP) se considera protegida. Las redes ya guardadas usan el
    // perfil de NetworkManager y conectan directamente.
    function isSecure(network) {
        if (!network || network.security === undefined)
            return false;
        return network.security !== WifiSecurityType.Open
            && network.security !== WifiSecurityType.Owe;
    }

    function needsPassword(network) {
        return root.isSecure(network) && network.known !== true;
    }

    function networkKey(network) {
        if (!network)
            return "";
        const device = network.device ? String(network.device.name || "") : "";
        return device + "|" + String(network.name || "");
    }

    function clearPassword() {
        root.pendingNetwork = null;
        root.pendingNetworkKey = "";
        root.passwordText = "";
    }

    function handleActivated(network) {
        if (!network)
            return;
        if (network.connected) {
            root.clearPassword();
            root.activated(network);
            return;
        }
        if (root.needsPassword(network)) {
            if (root.pendingNetwork === network) {
                root.clearPassword();
                return;
            }
            root.pendingNetwork = network;
            root.pendingNetworkKey = root.networkKey(network);
            root.passwordText = "";
            return;
        }
        root.clearPassword();
        root.activated(network);
    }

    function submitPassword() {
        if (!root.pendingNetwork || root.passwordText.length === 0)
            return;
        const network = root.pendingNetwork;
        const password = root.passwordText;
        root.clearPassword();
        root.pskSubmitted(network, password);
    }

    Text {
        width: parent.width
        text: "Redes"
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 11
    }

    Text {
        width: parent.width
        visible: root.networks.length === 0
        text: "No hay redes"
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 12
    }

    Repeater {
        model: root.networks

        delegate: Column {
            id: entry
            required property var modelData

            property bool confirmForget: false

            readonly property bool isConnected: entry.modelData.connected === true
            readonly property bool isKnown: entry.modelData.known === true
            readonly property string networkKey: root.networkKey(entry.modelData)
            readonly property bool passwordOpen: root.pendingNetworkKey.length > 0
                && (root.pendingNetwork === entry.modelData
                    || entry.networkKey === root.pendingNetworkKey)

            width: parent.width
            spacing: 4

            StyledSurface {
                id: row
                width: parent.width
                height: 44
                radius: Theme.radius
                variant: rowHover.hovered ? "focus" : "chip"
                showBorder: false

                HoverHandler {
                    id: rowHover
                    cursorShape: Qt.PointingHandCursor
                }

                IconImage {
                    id: signalIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 16
                    source: IconResolver.firstOf(
                        WifiNetworks.signalIcon(entry.modelData.signalStrength))
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: entry.modelData.connected
                            ? Theme.m3Primary : Theme.iconTint
                    }
                }

                Text {
                    anchors.left: signalIcon.right
                    anchors.leftMargin: 10
                    anchors.right: rowCheck.visible
                        ? rowCheck.left
                        : (forgetButton.visible ? forgetButton.left : parent.right)
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: WifiNetworks.label(entry.modelData)
                    color: entry.modelData.connected ? Theme.m3Primary : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: entry.modelData.connected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                IconImage {
                    id: rowCheck
                    visible: entry.modelData.connected === true
                    anchors.right: forgetButton.visible
                        ? forgetButton.left : parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 16
                    source: root.checkSource
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.m3Primary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.handleActivated(entry.modelData)
                }

                // Acción de olvidar: dos toques para confirmar y no perder
                // una red guardada por accidente en la pantalla táctil.
                StyledSurface {
                    id: forgetButton
                    visible: entry.isKnown
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(58, forgetLabel.implicitWidth + 16)
                    height: 36
                    radius: 10
                    variant: entry.confirmForget
                        ? "primary"
                        : (forgetHover.hovered ? "focus" : "chip")
                    showBorder: false
                    z: 2

                    Text {
                        id: forgetLabel
                        anchors.centerIn: parent
                        text: entry.confirmForget ? "¿Olvidar?" : "Olvidar"
                        color: entry.confirmForget
                            ? Theme.surfaceItemColor("primary")
                            : Theme.m3Error
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: forgetHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!entry.confirmForget) {
                                entry.confirmForget = true;
                                return;
                            }
                            entry.confirmForget = false;
                            root.forgetRequested(entry.modelData);
                        }
                    }
                }
            }

            // Formulario táctil de contraseña para redes seguras nuevas.
            StyledSurface {
                id: passwordForm
                visible: entry.passwordOpen
                width: parent.width
                height: visible ? passwordColumn.implicitHeight + 16 : 0
                radius: Theme.radius
                variant: "internalbg"
                showBorder: true
                clip: true

                onVisibleChanged: {
                    if (visible) {
                        passwordInput.text = root.passwordText;
                        passwordInput.forceActiveFocus();
                    } else {
                        passwordInput.text = "";
                    }
                }

                Column {
                    id: passwordColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 8

                    StyledSurface {
                        width: parent.width
                        height: 40
                        radius: 10
                        variant: passwordInput.activeFocus ? "focus" : "chip"
                        showBorder: true

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passwordInput.text.length === 0
                            text: "Contraseña"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                        }

                        TextInput {
                            id: passwordInput
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            height: 36
                            clip: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 13
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            inputMethodHints: Qt.ImhSensitiveData
                                | Qt.ImhNoPredictiveText
                            selectByMouse: true
                            onTextEdited: root.passwordText = text
                            onAccepted: root.submitPassword()
                        }
                    }

                    Row {
                        spacing: 8

                        StyledSurface {
                            width: cancelLabel.implicitWidth + 24
                            height: 38
                            radius: 10
                            variant: cancelHover.hovered ? "focus" : "chip"
                            showBorder: false

                            Text {
                                id: cancelLabel
                                anchors.centerIn: parent
                                text: "Cancelar"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                            }

                            HoverHandler {
                                id: cancelHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearPassword()
                            }
                        }

                        StyledSurface {
                            width: connectLabel.implicitWidth + 28
                            height: 38
                            radius: 10
                            variant: root.passwordText.length > 0
                                ? "primary" : "chip"
                            showBorder: false
                            opacity: root.passwordText.length > 0 ? 1 : 0.55

                            Text {
                                id: connectLabel
                                anchors.centerIn: parent
                                text: "Conectar"
                                color: root.passwordText.length > 0
                                    ? Theme.surfaceItemColor("primary")
                                    : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            HoverHandler {
                                cursorShape: root.passwordText.length > 0
                                    ? Qt.PointingHandCursor : Qt.ArrowCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: root.passwordText.length > 0
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.submitPassword()
                            }
                        }
                    }
                }
            }
        }
    }
}
