pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Discos/dispositivos montados para el módulo extra de dock y barra
// dock. Solo entran montajes removibles/externos (USB, discos
// secundarios y lo montado bajo /run/media, /media o /mnt); nunca la
// raíz, /home, /boot ni tmpfs internos. Sondeo ligero con lsblk cada
// 4 s y solo si el módulo está encendido en alguna superficie: sin
// dispositivos, el módulo no ocupa espacio ni deja hueco.
Item {
    id: root
    visible: false

    property var disks: []
    property int revision: 0
    readonly property bool hasDisks: root.disks.length > 0
    readonly property var fullest: {
        let best = null;
        for (const d of root.disks) {
            if (!best || d.percent > best.percent)
                best = d;
        }
        return best;
    }
    readonly property int fullestPercent: root.fullest
        ? root.fullest.percent : 0

    signal refreshed

    readonly property bool wanted: {
        const rev = Modules.revision;
        return Modules.enabled("dock", "disks")
            || Modules.enabled("bardock", "disks");
    }

    function formatBytes(bytes) {
        const units = ["B", "KB", "MB", "GB", "TB", "PB"];
        let value = Number(bytes) || 0;
        let unit = 0;
        while (value >= 1000 && unit < units.length - 1) {
            value /= 1000;
            unit++;
        }
        const text = value >= 100 || unit === 0
            ? Math.round(value).toString()
            : value.toFixed(1).replace(".", ",");
        return text + " " + units[unit];
    }

    function refresh() {
        if (!probe.running)
            probe.running = true;
    }

    function collect(devices, inherited, out, seen) {
        for (const dev of devices || []) {
            const removable = !!(dev.rm || dev.hotplug
                || inherited.removable);
            const tran = dev.tran || inherited.tran || "";
            const mount = dev.mountpoint || "";
            const fstype = dev.fstype || "";
            const type = dev.type || "";
            const externalPath = mount.indexOf("/run/media/") === 0
                || mount.indexOf("/media/") === 0
                || mount.indexOf("/mnt/") === 0;
            const systemPath = ["/", "/boot", "/boot/efi", "/home",
                "/var", "/usr", "/etc", "/opt", "/root"].indexOf(mount) >= 0;
            const badFs = ["", "swap", "tmpfs", "devtmpfs", "squashfs",
                "overlay", "proc", "sysfs", "cgroup2"].indexOf(fstype) >= 0;
            const diskType = ["part", "disk", "crypt", "lvm"]
                .indexOf(type) >= 0;
            if (mount.charAt(0) === "/" && !systemPath && !badFs
                    && diskType && (removable || externalPath)
                    && !seen[mount]) {
                seen[mount] = true;
                const size = Number(dev.size) || 0;
                const used = Number(dev.fsused) || 0;
                const base = mount.split("/").filter(s => s !== "")
                    .pop() || dev.name;
                out.push({
                    name: dev.label || base,
                    device: "/dev/" + dev.name,
                    mount: mount,
                    size: size,
                    used: used,
                    percent: size > 0
                        ? Math.max(0, Math.min(100,
                            Math.round(used * 100 / size))) : 0,
                    removable: removable,
                    tran: tran
                });
            }
            root.collect(dev.children, {
                removable: removable,
                tran: tran
            }, out, seen);
        }
    }

    Process {
        id: probe
        command: ["lsblk", "-J", "-b", "-o",
            "NAME,LABEL,MOUNTPOINT,RM,HOTPLUG,TYPE,FSTYPE,SIZE,FSUSED,TRAN"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(String(text || "{}"));
                    const found = [];
                    root.collect(data.blockdevices, {
                        removable: false,
                        tran: ""
                    }, found, {});
                    found.sort((a, b) => a.name.localeCompare(b.name));
                    if (JSON.stringify(found)
                            !== JSON.stringify(root.disks)) {
                        root.disks = found;
                        root.revision++;
                    }
                } catch (e) {
                    // lsblk ausente o salida rota: sin discos, sin ruido.
                    if (root.disks.length > 0) {
                        root.disks = [];
                        root.revision++;
                    }
                }
                root.refreshed();
            }
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && root.disks.length > 0) {
                root.disks = [];
                root.revision++;
            }
        }
    }

    Timer {
        interval: 4000
        repeat: true
        running: root.wanted
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
