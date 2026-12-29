pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

QtObject {
    property list<int> spec: []
    property int clients: 0
    function acquire() { clients++ }
    function release() { clients = Math.max(0, clients - 1) }

    property FileView waves: FileView {
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.cache/caparazon/waves.json"
        watchChanges: false
        printErrors: false
        JsonAdapter {
            id: adapter
            property list<int> spec: []
        }
    }
    property Timer timer: Timer {
        running: clients > 0 && !GameMode.active
        interval: 42
        repeat: true
        onTriggered: {
            waves.reload();
            spec = adapter.spec;
        }
    }
}
