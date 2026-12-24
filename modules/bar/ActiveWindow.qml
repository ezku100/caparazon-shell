import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

// Ventana activa, alimentada por ActiveWindowService.
// Icono de la app (tintado como los de la bandeja) + nombre de la app.
// El título de la ventana no se muestra: el módulo queda compacto.
Item {
    id: root

    property string appId: ""
    property bool compact: false
    // Vertical: sólo el icono; el nombre no cabe en 40 px.
    property bool vertical: false
    // Barra estrecha: sólo el icono, sin nombre, para no empujar al centro.
    property bool tight: false
    // La barra lo oculta por completo cuando no cabe.
    property bool allowed: true

    readonly property bool isDesktop: root.appId === "plasmashell"

    readonly property var entry: {
        if (!root.appId || root.isDesktop)
            return null;

        const id = root.appId.endsWith(".desktop")
            ? root.appId
            : root.appId + ".desktop";

        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(root.appId);
    }

    readonly property string appName: {
        if (root.isDesktop)
            return "Desktop";

        if (root.entry && root.entry.name)
            return displayName(root.entry.name);

        return prettyAppId(root.appId);
    }

    function displayName(name) {
        if (!name)
            return "";

        // Muchos .desktop de Linux ponen el Name en minúsculas
        // ("limusic", "kitty"). Respetamos nombres ya capitalizados.
        if (name === name.toLowerCase())
            return name.charAt(0).toUpperCase() + name.slice(1);

        return name;
    }

    readonly property string iconName: root.isDesktop
        ? "emblem-pika"
        : (root.entry && root.entry.icon ? root.entry.icon : root.appId)

    readonly property string iconSource: root.appId !== ""
        ? IconResolver.source(root.iconName, "application-x-executable")
        : ""

    function prettyAppId(id) {
        if (!id)
            return "";
        let name = id.replace(/\.desktop$/, "").split(".").pop();
        name = name.replace(/[-_]/g, " ");
        return name.replace(/\b\w/g, function(c) { return c.toUpperCase(); });
    }

    implicitWidth: visible ? row.implicitWidth : 0
    implicitHeight: root.vertical ? 26 : Theme.barHeight
    visible: root.allowed && appId !== ""

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Item {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.appId !== ""
            width: 26
            height: 26

            // Mismo fondo circular que el indicador de perfil de energía.
            StyledSurface {
                anchors.fill: parent
                variant: "chip"
                radius: width / 2
                showBorder: false
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: root.iconSource
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: Theme.iconTintMuted
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.vertical && !root.tight && root.appName !== ""
            width: Math.min(root.compact ? 110 : 170, implicitWidth)
            text: root.appName
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }
}
