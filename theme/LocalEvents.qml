pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Eventos locales del calendario: cumpleaños, pendientes y recordatorios
// que viven sólo en esta máquina, sin cuentas ni sincronización.
//
// Se guardan en ~/.config/caparazon/local-events.json. Cada evento puede
// repetirse cada año (cumpleaños) y avisar con una notificación en el
// momento o antes (15 min, 1 h, 1 día). El aviso se marca por ocurrencia
// para no repetirlo.
QtObject {
    id: root

    readonly property string configDir: Quickshell.env("HOME")
        + "/.config/caparazon"
    readonly property string configPath: root.configDir
        + "/local-events.json"

    property var events: []
    property bool loaded: false

    function save() {
        if (!root.loaded)
            return;
        writer.command = [
            "bash", "-c",
            "mkdir -p \"$2\"; printf '%s\\n' \"$1\" > \"$3.tmp\" && mv \"$3.tmp\" \"$3\"",
            "bash",
            JSON.stringify({ events: root.events }),
            root.configDir,
            root.configPath
        ];
        writer.running = true;
    }

    function addEvent(title, date, time, remindMinutes, repeatYearly) {
        const clean = String(title || "").trim();
        if (clean.length === 0 || !date)
            return;
        const next = root.events.slice();
        next.push({
            id: Date.now().toString(36) + Math.floor(Math.random() * 1e6),
            title: clean,
            date: date,
            time: time || "",
            remind: remindMinutes,
            yearly: repeatYearly === true,
            notifiedFor: ""
        });
        root.events = next;
        root.save();
        root.checkReminders();
    }

    function removeEvent(id) {
        root.events = root.events.filter(function(event) {
            return event.id !== id;
        });
        root.save();
    }

    // Eventos que caen en un día "AAAA-MM-DD", incluidos los anuales.
    function eventsForDay(key) {
        const monthDay = key.substr(5);
        return root.events.filter(function(event) {
            return event.date === key
                || (event.yearly && event.date.substr(5) === monthDay);
        });
    }

    function hasEvents(key) {
        return root.eventsForDay(key).length > 0;
    }

    function occurrence(event, year) {
        const parts = event.date.split("-");
        const y = event.yearly ? year : Number(parts[0]);
        const time = event.time && event.time.indexOf(":") > 0
            ? event.time.split(":") : ["9", "0"];
        return new Date(y, Number(parts[1]) - 1, Number(parts[2]),
            Number(time[0]), Number(time[1]));
    }

    function checkReminders() {
        if (!root.loaded)
            return;
        const now = new Date();
        let changed = false;
        const next = root.events.map(function(event) {
            if (event.remind === null || event.remind === undefined
                    || event.remind < 0)
                return event;
            // Ocurrencia de este año y la siguiente, por si el aviso de
            // un evento de enero cae en diciembre.
            for (let i = 0; i < 2; ++i) {
                const when = root.occurrence(event, now.getFullYear() + i);
                const due = new Date(when.getTime()
                    - event.remind * 60000);
                const key = when.toISOString();
                if (now >= due && now < new Date(when.getTime() + 86400000)
                        && event.notifiedFor !== key) {
                    const label = event.time
                        ? event.title + " · " + event.time
                        : event.title;
                    Quickshell.execDetached([
                        "gdbus", "call", "--session",
                        "--dest", "org.freedesktop.Notifications",
                        "--object-path", "/org/freedesktop/Notifications",
                        "--method", "org.freedesktop.Notifications.Notify",
                        "Caparazón Shell", "0", "appointment-soon",
                        "Recordatorio", label, "[]", "{}", "5000"
                    ]);
                    event = Object.assign({}, event, { notifiedFor: key });
                    changed = true;
                }
            }
            return event;
        });
        if (changed) {
            root.events = next;
            root.save();
        }
    }

    property Timer reminderTimer: Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.checkReminders()
    }

    property Process ensureFile: Process {
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"events\":[]}' > \"$2\"",
            "bash",
            root.configDir,
            root.configPath
        ]
        onExited: file.reload()
    }

    property Process writer: Process {}

    property FileView file: FileView {
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                root.events = data && data.events ? data.events : [];
            } catch (error) {
                root.events = [];
            }
            root.loaded = true;
            root.checkReminders();
        }
    }
}
