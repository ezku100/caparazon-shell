import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "BatteryInfo.js" as BatteryInfo

/*
  Energía y batería: carga, perfil de energía y bloqueo de pantalla.

  "Mantener despierto" es el mismo estado global que la tile de Configs
  rápidas y dura lo que la sesión de la shell. El bloqueo automático, en
  cambio, es el ajuste de Plasma y persiste; en otros compositores
  caparazon-wm lo da por no disponible y su tarjeta no aparece.
*/
Flickable {
    id: root

    property var quickState: null
    // La categoría está a la vista: al volver a ella se relee el estado,
    // que puede haber cambiado desde KDE o desde la barra.
    property bool active: false

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // ── Batería ───────────────────────────────────────────────────────
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: root.battery !== null
        && root.battery.isLaptopBattery === true
    readonly property int level: root.hasBattery
        ? Math.round(root.battery.percentage * 100) : 0
    readonly property bool onBattery: UPower.onBattery
    // La batería física: la agregada de UPower no informa de la salud.
    readonly property var physicalBattery: {
        const all = UPower.devices ? UPower.devices.values : [];
        return all.find((device) => device.isLaptopBattery) || null;
    }
    // Ratón, teclado, auriculares… que publican su propia carga.
    readonly property var peripherals: {
        const all = UPower.devices ? UPower.devices.values : [];
        return all.filter((device) => !device.powerSupply && device.isPresent
            && device.type !== UPowerDeviceType.LinePower);
    }

    // ── Perfil de energía (CLI) ───────────────────────────────────────
    property string powerProfile: ""
    property var powerChoices: []

    // ── Bloqueo automático (CLI) ──────────────────────────────────────
    property bool lockAvailable: false
    property bool autolock: false
    property int lockMinutes: 0
    property string error: ""

    function refresh() {
        profileQuery.running = true;
        lockQuery.running = true;
    }

    function setProfile(key) {
        if (profileApply.running || key === root.powerProfile)
            return;
        root.powerProfile = key;
        profileApply.command = ["caparazon-wm", "power-profile", "--set", key];
        profileApply.running = true;
    }

    function setLock(option, value) {
        if (lockApply.running)
            return;
        lockApply.command = ["caparazon-wm", "screen-lock", option, value];
        lockApply.running = true;
    }

    Component.onCompleted: root.refresh()
    onActiveChanged: {
        if (root.active)
            root.refresh();
    }

    Process {
        id: profileQuery
        command: ["caparazon-wm", "power-profile"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const doc = JSON.parse(text);
                    root.powerChoices = Array.isArray(doc.choices) ? doc.choices : [];
                    root.powerProfile = doc.profile || "";
                } catch (e) {
                    console.log("caparazon: perfil de energía ilegible:", e);
                }
            }
        }
    }

    Process {
        id: lockQuery
        command: ["caparazon-wm", "screen-lock"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const doc = JSON.parse(text);
                    root.lockAvailable = doc.available === true;
                    root.autolock = doc.autolock === true;
                    root.lockMinutes = Number(doc.timeout) || 0;
                } catch (e) {
                    console.log("caparazon: estado del bloqueo ilegible:", e);
                }
            }
        }
    }

    // Tras aplicar se relee siempre: manda lo que quedó, no lo que se pidió.
    Process {
        id: profileApply
        onExited: (exitCode) => {
            root.error = exitCode === 0
                ? "" : "No se pudo cambiar el perfil de energía.";
            profileQuery.running = true;
        }
    }

    Process {
        id: lockApply
        onExited: (exitCode) => {
            root.error = exitCode === 0
                ? "" : "No se pudo cambiar el bloqueo automático.";
            lockQuery.running = true;
        }
    }

    component Detail: RowLayout {
        id: detail

        property string label: ""
        property string value: ""

        Layout.fillWidth: true
        spacing: 10

        Text {
            Layout.fillWidth: true
            text: detail.label
            textFormat: Text.PlainText
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            text: detail.value
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    ColumnLayout {
        id: body

        width: root.width
        spacing: 12

        Text {
            Layout.fillWidth: true
            text: "Energía y batería"
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }

        Text {
            Layout.fillWidth: true
            visible: root.error !== ""
            text: root.error
            color: Theme.m3Error
            font.family: Theme.fontUI
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        ConfigCard {
            Layout.fillWidth: true
            visible: root.hasBattery
            iconKind: "battery"
            title: root.level + " %"
            subtitle: root.hasBattery
                ? BatteryInfo.stateText(root.battery.state,
                    root.battery.timeToEmpty, root.battery.timeToFull)
                : ""

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 10
                radius: ShellLayout.retroRadius(height / 2)
                color: Theme.chipHover

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, root.level / 100))
                    height: parent.height
                    radius: parent.radius
                    color: root.level <= 20 && root.onBattery
                        ? Theme.m3Error : Theme.m3Primary
                }
            }

            Detail {
                visible: root.hasBattery && Math.abs(root.battery.changeRate) >= 0.1
                label: root.onBattery ? "Consumo" : "Potencia de carga"
                value: root.hasBattery
                    ? Math.abs(root.battery.changeRate).toFixed(1) + " W" : ""
            }

            Detail {
                visible: root.physicalBattery !== null
                    && root.physicalBattery.healthSupported
                label: "Salud de la batería"
                value: root.physicalBattery
                    ? Math.round(root.physicalBattery.healthPercentage) + " %" : ""
            }
        }

        ConfigCard {
            Layout.fillWidth: true
            visible: root.powerChoices.length > 0
            iconKind: "trend"
            title: "Perfil de energía"
            subtitle: "Rendimiento frente a duración de la batería"

            SegmentedChoice {
                Layout.fillWidth: true
                options: BatteryInfo.profileOptions(root.powerChoices)
                value: root.powerProfile
                onPicked: (key) => root.setProfile(key)
            }
        }

        ConfigCard {
            Layout.fillWidth: true
            iconKind: "lock"
            title: "Bloqueo y suspensión"
            subtitle: "Qué pasa cuando no usas el equipo"

            SettingSwitch {
                Layout.fillWidth: true
                label: "Mantener despierto"
                note: "Impide por ahora el bloqueo y la suspensión por inactividad"
                available: root.quickState !== null
                value: root.quickState ? root.quickState.keepAwake : false
                onToggled: root.quickState.keepAwake = !root.quickState.keepAwake
            }

            SettingSwitch {
                Layout.fillWidth: true
                visible: root.lockAvailable
                label: "Bloqueo automático"
                note: root.autolock
                    ? "Pide la contraseña tras " + root.lockMinutes + " min sin uso"
                    : "La pantalla no se bloquea sola"
                value: root.autolock
                onToggled: root.setLock("--set", root.autolock ? "off" : "on")
            }

            SegmentedChoice {
                Layout.fillWidth: true
                visible: root.lockAvailable && root.autolock
                options: BatteryInfo.lockOptions(root.lockMinutes)
                value: String(root.lockMinutes)
                onPicked: (key) => root.setLock("--timeout", key)
            }
        }

        ConfigCard {
            Layout.fillWidth: true
            visible: root.peripherals.length > 0
            iconKind: "battery"
            title: "Otros dispositivos"
            subtitle: "Accesorios con batería propia"

            Repeater {
                model: root.peripherals

                delegate: Detail {
                    required property var modelData
                    label: modelData.model || "Dispositivo"
                    value: Math.round(modelData.percentage * 100) + " %"
                }
            }
        }
    }
}
