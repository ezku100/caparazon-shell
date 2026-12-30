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

    readonly property bool isDesktop: root.appId === "plasmashell"
    // La ventana de la propia shell se presenta como Caparazón Shell,
    // no como Quickshell.
    readonly property bool isOwnShell: {
        const id = root.appId.toLowerCase();
        return id.indexOf("quickshell") !== -1 || id.indexOf("caparazon") !== -1;
    }

    // Juegos de Steam: la ventana se llama steam_app_<appid> y su
    // .desktop no siempre se llama igual (BLOODSTRIKE.desktop), así
    // que se busca por el rungameid del Exec o el icono steam_icon_.
    readonly property string steamAppId: {
        const m = root.appId.toLowerCase().match(/steam[_-]app[_-](\d+)/);
        return m ? m[1] : "";
    }

    property int entriesRevision: 0
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.entriesRevision += 1;
        }
    }

    readonly property var steamEntry: {
        root.entriesRevision;
        if (!root.steamAppId)
            return null;
        const byName = DesktopEntries.byId("steam_app_" + root.steamAppId + ".desktop");
        if (byName)
            return byName;
        const entries = DesktopEntries.applications
            ? DesktopEntries.applications.values : [];
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i];
            if (!e)
                continue;
            const exec = String(e.execString || "");
            const icon = String(e.icon || "");
            if (exec.indexOf("rungameid/" + root.steamAppId) !== -1
                    || icon === "steam_icon_" + root.steamAppId)
                return e;
        }
        return null;
    }

    readonly property var entry: {
        if (!root.appId || root.isDesktop)
            return null;

        if (root.steamEntry)
            return root.steamEntry;

        const id = root.appId.endsWith(".desktop")
            ? root.appId
            : root.appId + ".desktop";

        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(root.appId);
    }

    readonly property string appName: {
        if (root.isOwnShell)
            return "猫 Caparazón Shell";

        if (root.isDesktop)
            return "Escritorio";

        if (root.entry && root.entry.name)
            return root.steamAppId
                ? steamDisplayName(root.entry.name)
                : displayName(root.entry.name);

        if (root.steamAppId)
            return "Steam";

        return prettyAppId(root.appId);
    }

    // Steam pone nombres en mayúsculas (BLOODSTRIKE): se presentan
    // con capitalización normal sin tocar nombres ya mixtos.
    function steamDisplayName(name) {
        if (name === name.toUpperCase() && /[A-Z]/.test(name)) {
            return name.toLowerCase().replace(/\w/g, function(c) {
                return c.toUpperCase();
            });
        }
        return name;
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

    // Icono de la distro para el escritorio: primer nombre que exista en
    // el tema; si ninguno existe, el circulito pinta el kanji 猫.
    readonly property string distroIcon: root.findIcon([
        "soplos", "distributor-logo-soplos", "emblem-soplos",
        "distributor-logo-pikaos", "distributor-logo-pika-os",
        "pikaos", "pika-os", "pikaos-logo", "emblem-pika",
        "distributor-logo-debian", "emblem-debian",
        "distributor-logo-archlinux", "distributor-logo-arch",
        "distributor-logo-fedora", "distributor-logo-opensuse",
        "distributor-logo-kubuntu", "distributor-logo-ubuntu",
        "distributor-logo-cachyos", "distributor-logo-bazzite"
    ])
    readonly property bool showKanji: root.isOwnShell
        || (root.isDesktop && root.distroIcon === "")

    function findIcon(names) {
        for (let i = 0; i < names.length; ++i) {
            const path = IconResolver.resolved(names[i]);
            if (path && path.length > 0)
                return path;
        }
        return "";
    }

    readonly property string iconName: root.entry && root.entry.icon
        ? root.entry.icon
        : (root.steamAppId ? "steam_icon_" + root.steamAppId : root.appId)

    readonly property string iconSource: root.isDesktop
        ? root.distroIcon
        : (root.appId !== ""
            ? IconResolver.source(root.iconName, "application-x-executable")
            : "")

    function prettyAppId(id) {
        if (!id)
            return "";
        let name = id.replace(/\.desktop$/, "").split(".").pop();
        name = name.replace(/[-_]/g, " ");
        return name.replace(/\b\w/g, function(c) { return c.toUpperCase(); });
    }

    implicitWidth: visible ? row.implicitWidth : 0
    implicitHeight: root.vertical ? 26 : Theme.barHeight
    visible: appId !== ""

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Item {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.appId !== ""
            width: 26
            height: 26

            // Mismo fondo circular de cristal que el resto de la barra.
            GlassCard {
                anchors.fill: parent
                radius: ShellLayout.retroRadius(width / 2)
                fill: Theme.chipHover
                bevel: 5
            }

            Text {
                anchors.centerIn: parent
                visible: root.showKanji
                text: "猫"
                color: Theme.text
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            IconImage {
                anchors.centerIn: parent
                visible: !root.showKanji
                implicitSize: 16
                source: root.iconSource
                // El tinte de la barra manda sobre la app activa.
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: ShellLayout.barIconTint ? 1.0 : 0.0
                    colorizationColor: Theme.iconTint
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.vertical && root.appName !== ""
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
