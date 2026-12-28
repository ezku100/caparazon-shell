import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../profile"
import "../../theme"
import "../../components"
import "../icons"
import "CalendarMath.js" as Cal

// Categoría Calendario del menú secundario: mes con el clima integrado en
// cada día a la izquierda; reloj, notificaciones/eventos y acciones a la
// derecha.
Item {
    id: root

    property var notificationHistory: null
    // Estado global de la shell (no molestar, mantener despierto).
    property var quickState: null

    property string view: "notifications"
    property var selectedDay: root.today()

    signal overlayChanged(bool open)

    readonly property string selectedKey: Cal.dayKey(
        root.selectedDay.year, root.selectedDay.month, root.selectedDay.day)

    signal notificationActivated(string entry)

    readonly property var clockLocale: Qt.locale("es_MX")

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() + 1

    readonly property var grid: Cal.monthGrid(root.viewYear, root.viewMonth)
    readonly property string monthLabel: Cal.monthLabel(root.viewYear, root.viewMonth)

    // Pronóstico indexado por "AAAA-MM-DD" para pintarlo dentro de las celdas.
    readonly property var weatherByDay: {
        const map = {};
        for (let i = 0; i < weather.days.length; ++i) {
            const day = weather.days[i];
            if (day && day.date)
                map[day.date] = day;
        }
        return map;
    }

    readonly property string activityLabel: session.label.length > 0
        ? (session.systemWide ? "Sistema " : "Activo ") + session.label
        : ""
    readonly property string profileSubtitle:
        root.clockLocale.toString(clock.date, "dddd d 'de' MMMM")
        + (root.activityLabel.length > 0 ? "  ·  " + root.activityLabel : "")
    readonly property string periodLabel: {
        const raw = root.clockLocale.toString(clock.date, "ap")
            .replace(/[^A-Za-z]/g, "").toUpperCase();
        if (raw.length >= 2)
            return raw.charAt(0) + "." + raw.charAt(1) + ".";
        return raw;
    }
    readonly property string clockSubtitle: root.periodLabel
        + (root.activityLabel.length > 0 ? " · " + root.activityLabel : "")
    readonly property string clockTime: {
        const hour = clock.date.getHours() % 12;
        const hour12 = hour === 0 ? 12 : hour;
        const minute = clock.date.getMinutes();
        return (hour12 < 10 ? "0" : "") + hour12 + ":"
            + (minute < 10 ? "0" : "") + minute;
    }
    readonly property string selectedDayLabel: {
        const date = new Date(
            root.selectedDay.year, root.selectedDay.month - 1,
            root.selectedDay.day);
        return root.clockLocale.toString(date, "dddd d 'de' MMMM");
    }

    onViewYearChanged: root.updateRange()
    onViewMonthChanged: root.updateRange()

    function today() {
        const now = new Date();
        return {
            year: now.getFullYear(),
            month: now.getMonth() + 1,
            day: now.getDate()
        };
    }

    function setView(value) {
        if (value !== "events" && value !== "notifications")
            return;
        if (root.view === value)
            return;

        root.view = value;
        settings.setView(value);
    }

    // Eventos locales del día, con la forma que espera DayEvents.
    readonly property var localDayEvents: LocalEvents
        .eventsForDay(root.selectedKey).map(function(event) {
            return {
                name: event.title,
                start: root.selectedKey + "T"
                    + (event.time || "00:00") + ":00",
                all_day: !event.time,
                calendar_name: event.yearly ? "Local · anual" : "Local",
                color: Theme.m3Primary,
                local_id: event.id
            };
        })

    property int remindChoice: 0
    readonly property var remindOptions: [
        { label: "Sin aviso", minutes: -1 },
        { label: "En el momento", minutes: 0 },
        { label: "15 min antes", minutes: 15 },
        { label: "1 h antes", minutes: 60 },
        { label: "1 día antes", minutes: 1440 }
    ]
    property bool yearlyChoice: false
    property int eventHour: 9
    property int eventMinute: 0
    property bool eventHasTime: false
    property bool addFormOpen: false
    property bool eventPm: false
    readonly property string eventTimeLabel: {
        const h12 = root.eventHour % 12 === 0 ? 12 : root.eventHour % 12;
        return h12 + ":" + String(root.eventMinute).padStart(2, "0")
            + (root.eventHour < 12 ? " a. m." : " p. m.");
    }

    function selectDay(year, month, day) {
        root.selectedDay = { year: year, month: month, day: day };
    }

    function openLinkDialog() {
        linkDialog.opened = true;
        root.overlayChanged(true);
    }

    function updateRange() {
        const first = new Date(root.viewYear, root.viewMonth - 1, 1);
        const last = new Date(root.viewYear, root.viewMonth, 0);
        const from = new Date(first.getFullYear(), first.getMonth() - 1, 1);
        const to = new Date(last.getFullYear(), last.getMonth() + 1, 0);
        calendar.setRange(
            Cal.dayKey(from.getFullYear(), from.getMonth() + 1, from.getDate()),
            Cal.dayKey(to.getFullYear(), to.getMonth() + 1, to.getDate())
        );
    }

    function resetToToday() {
        const now = new Date();
        root.viewYear = now.getFullYear();
        root.viewMonth = now.getMonth() + 1;
        root.selectDay(now.getFullYear(), now.getMonth() + 1, now.getDate());
    }

    function shiftMonth(delta) {
        let month = root.viewMonth + delta;
        let year = root.viewYear;
        while (month < 1) {
            month += 12;
            year -= 1;
        }
        while (month > 12) {
            month -= 12;
            year += 1;
        }
        root.viewMonth = month;
        root.viewYear = year;
        root.selectDay(
            year, month, Math.min(root.selectedDay.day, Cal.monthDays(year, month)));
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    ProfileService {
        id: profile
    }

    SessionService {
        id: session
    }

    WeatherService {
        id: weather
    }

    PanelSettings {
        id: settings
        onLoadedChanged: {
            if (settings.loaded)
                root.view = settings.view;
        }
    }

    NotificationSoundSettings {
        id: notificationSound
    }

    CalendarService {
        id: calendar
    }

    Row {
        id: mainLayout
        anchors.fill: parent
        spacing: 12

        // ── Calendario del mes con pronóstico en cada día ─────────────
        Rectangle {
            id: calendarCard
            width: mainLayout.width - rightColumn.width - mainLayout.spacing
            height: mainLayout.height
            radius: Theme.radius
            color: "transparent"

            GlassCard {
                anchors.fill: parent
                radius: calendarCard.radius
                fill: Theme.chip
            }

            Column {
                id: calendarInner
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 14
                anchors.bottomMargin: 14
                spacing: 8

                Item {
                    id: monthHeader
                    width: parent.width
                    height: 30

                    // El badge G abre el diálogo de calendarios enlazados.
                    Rectangle {
                        id: googleBadge
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 24
                        radius: ShellLayout.retroRadius(12)
                        color: "transparent"
                        border.width: 1
                        border.color: calendar.linked ? "#4285F4" : Theme.m3OutlineVariant

                        Text {
                            anchors.centerIn: parent
                            text: "G"
                            color: calendar.linked ? "#4285F4" : Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.openLinkDialog()
                        }
                    }

                    Row {
                        anchors.left: googleBadge.right
                        anchors.leftMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5

                        Text {
                            text: Cal.monthName(root.viewMonth)
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }

                        Text {
                            text: root.viewYear
                            color: Theme.m3Primary
                            font.family: Theme.fontUI
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Item {
                            id: todayButton
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44
                            height: 24

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(12)
                                fill: Theme.chipHover
                                hovered: todayHover.hovered
                                bevel: 4
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Hoy"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            HoverHandler {
                                id: todayHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.resetToToday()
                            }
                        }

                        Item {
                            id: prevButton
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 24

                            Rectangle {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(12)
                                color: prevHover.hovered ? Theme.chipHover : "transparent"
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "‹"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 18
                            }

                            HoverHandler {
                                id: prevHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                onClicked: root.shiftMonth(-1)
                            }
                        }

                        Item {
                            id: nextButton
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 24

                            Rectangle {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(12)
                                color: nextHover.hovered ? Theme.chipHover : "transparent"
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "›"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 18
                            }

                            HoverHandler {
                                id: nextHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                onClicked: root.shiftMonth(1)
                            }
                        }
                    }
                }

                Item {
                    id: weekdayRow
                    width: parent.width
                    height: 16

                    Row {
                        anchors.fill: parent

                        Repeater {
                            model: Cal.WEEKDAY_LABELS

                            delegate: Text {
                                width: weekdayRow.width / 7
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                Item {
                    id: gridArea
                    width: parent.width
                    height: parent.height - monthHeader.height - weekdayRow.height
                        - 2 * calendarInner.spacing

                    Column {
                        id: weeksColumn
                        anchors.fill: parent
                        spacing: 4

                        Repeater {
                            model: root.grid

                            delegate: Row {
                                id: weekRow
                                width: weeksColumn.width
                                height: (weeksColumn.height
                                    - 5 * weeksColumn.spacing) / 6

                                Repeater {
                                    model: modelData

                                    delegate: Item {
                                        id: cellItem
                                        property var cell: modelData
                                        property bool today: cell.current
                                            && Cal.isToday(cell.year, cell.month, cell.day)
                                        property bool selected: Cal.isSameDay(
                                            root.selectedDay,
                                            {
                                                year: cell.year,
                                                month: cell.month,
                                                day: cell.day
                                            })
                                        property var colors: Cal.colorsForDay(
                                            calendar.byDay, cell.year, cell.month,
                                            cell.day, calendar.calendarIds())
                                        property bool hasLocal:
                                            LocalEvents.hasEvents(Cal.dayKey(
                                                cell.year, cell.month, cell.day))
                                        property var forecast: root.weatherByDay[
                                            Cal.dayKey(cell.year, cell.month, cell.day)]
                                            || null

                                        width: weekRow.width / 7
                                        height: weekRow.height

                                        GlassCard {
                                            id: cellBackground
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            radius: ShellLayout.retroRadius(10)
                                            fill: Theme.chipHover
                                            active: cellItem.selected
                                            hovered: cellHover.hovered
                                                && cellItem.cell.current
                                            opacity: cellItem.cell.current ? 1 : 0.4
                                            bevel: 4
                                        }

                                        // Hoy sin seleccionar: filo de acento.
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            radius: ShellLayout.retroRadius(10)
                                            visible: cellItem.today && !cellItem.selected
                                            color: "transparent"
                                            border.width: 1
                                            border.color: Theme.m3Primary
                                            opacity: cellItem.cell.current ? 1 : 0.4
                                        }

                                        HoverHandler {
                                            id: cellHover
                                            cursorShape: Qt.PointingHandCursor
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.leftMargin: 8
                                            anchors.topMargin: 6
                                            text: cellItem.cell.day
                                            color: cellItem.selected
                                                ? Theme.m3OnPrimary
                                                : (cellItem.cell.current
                                                    ? Theme.text : Theme.textDim)
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: cellItem.today || cellItem.selected
                                                ? Font.DemiBold : Font.Normal
                                        }

                                        // Puntos de calendarios con eventos (tope 3).
                                        Row {
                                            anchors.left: parent.left
                                            anchors.bottom: parent.bottom
                                            anchors.leftMargin: 8
                                            anchors.bottomMargin: 7
                                            spacing: 2
                                            visible: (cellItem.colors.length > 0
                                                || cellItem.hasLocal)
                                                && !(cellItem.selected && cellItem.width >= 46)
                                            z: 2

                                            Repeater {
                                                model: cellItem.colors.length > 3
                                                    ? [Theme.textDim]
                                                    : cellItem.colors

                                                delegate: Rectangle {
                                                    width: 4
                                                    height: 4
                                                    radius: ShellLayout.retroRadius(2)
                                                    color: modelData
                                                }
                                            }

                                            Rectangle {
                                                visible: cellItem.hasLocal
                                                width: 4
                                                height: 4
                                                radius: ShellLayout.retroRadius(2)
                                                color: Theme.m3Primary
                                            }
                                        }

                                        // Etiqueta "Evento" sobre el día elegido.
                                        Rectangle {
                                            id: eventPill
                                            visible: cellItem.colors.length > 0
                                                && cellItem.selected
                                                && cellItem.width >= 46
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.topMargin: 7
                                            anchors.rightMargin: 6
                                            height: 14
                                            width: eventText.implicitWidth + 8
                                            radius: ShellLayout.retroRadius(7)
                                            color: Qt.alpha(Theme.m3OnPrimary, 0.22)
                                            z: 2

                                            Text {
                                                id: eventText
                                                anchors.centerIn: parent
                                                text: "Evento"
                                                color: Theme.m3OnPrimary
                                                font.family: Theme.fontUI
                                                font.pixelSize: 7
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        // Clima del día: icono y máxima.
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 6
                                            spacing: 3
                                            visible: cellItem.forecast !== null
                                                && !isNaN(cellItem.forecast.max)
                                            z: 2

                                            IconImage {
                                                anchors.verticalCenter: parent.verticalCenter
                                                implicitSize: 13
                                                source: IconResolver.firstOf([
                                                    weather.iconFor(cellItem.forecast
                                                        ? cellItem.forecast.code : -1),
                                                    "weather-few-clouds"
                                                ])
                                                layer.enabled: true
                                                layer.effect: MultiEffect {
                                                    colorization: 1.0
                                                    colorizationColor: cellItem.selected
                                                        ? Theme.m3OnPrimary
                                                        : (cellItem.cell.current
                                                            ? Theme.text : Theme.textDim)
                                                }
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: cellItem.forecast
                                                    ? cellItem.forecast.max + "°" : ""
                                                color: cellItem.selected
                                                    ? Theme.m3OnPrimary
                                                    : (cellItem.cell.current
                                                        ? Theme.text : Theme.textDim)
                                                font.family: Theme.fontUI
                                                font.pixelSize: 9
                                                font.weight: Font.Medium
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: root.selectDay(
                                                cellItem.cell.year,
                                                cellItem.cell.month,
                                                cellItem.cell.day)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Columna derecha: reloj, notificaciones/eventos ────────────
        Column {
            id: rightColumn
            width: Math.max(220, Math.min(280,
                Math.round(mainLayout.width * 0.36)))
            height: mainLayout.height
            spacing: 10

            Item {
                id: clockHeader
                width: parent.width
                height: 74

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        text: root.clockTime
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 46
                        font.weight: Font.DemiBold
                        lineHeight: 0.95
                    }

                    Text {
                        text: root.clockSubtitle
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        width: rightColumn.width - weatherPill.width - 8
                    }
                }

                Item {
                    id: weatherPill
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    visible: weather.ready
                    width: weatherPillRow.width + 20
                    height: 30

                    GlassCard {
                        anchors.fill: parent
                        radius: ShellLayout.retroRadius(15)
                        fill: Theme.chipHover
                        active: true
                        bevel: 4
                    }

                    Row {
                        id: weatherPillRow
                        anchors.centerIn: parent
                        spacing: 5

                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 15
                            source: IconResolver.firstOf([
                                weather.iconFor(weather.code), "weather-few-clouds"
                            ])
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: Theme.m3OnPrimary
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: isNaN(weather.temperature)
                                ? "" : Math.round(weather.temperature) + "°C"
                            color: Theme.m3OnPrimary
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            Item {
                id: switchRow
                width: parent.width
                height: 28

                Row {
                    anchors.fill: parent
                    spacing: 4

                    Repeater {
                        model: [
                            { key: "notifications", label: "Notificaciones" },
                            { key: "events", label: "Eventos" }
                        ]

                        delegate: Item {
                            id: viewButton
                            required property var modelData
                            readonly property bool active: root.view === modelData.key
                            width: (switchRow.width - 4) / 2
                            height: switchRow.height

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(12)
                                fill: Theme.chip
                                active: viewButton.active
                                hovered: viewHover.hovered
                                bevel: 4
                            }

                            Text {
                                anchors.centerIn: parent
                                text: viewButton.modelData.label
                                color: viewButton.active
                                    ? Theme.m3OnPrimary : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: viewButton.active
                                    ? Font.DemiBold : Font.Normal
                            }

                            HoverHandler {
                                id: viewHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                onClicked: root.setView(viewButton.modelData.key)
                            }
                        }
                    }
                }
            }

            Item {
                id: rightContent
                width: parent.width
                height: rightColumn.height - clockHeader.height - switchRow.height
                    - 2 * rightColumn.spacing

                NotificationHistory {
                    anchors.fill: parent
                    visible: root.view === "notifications"
                    model: root.notificationHistory
                    quickState: root.quickState
                    showTitle: true
                    showVolumeControl: true
                    volume: notificationSound.volume
                    onVolumeCommitted: (value) =>
                        notificationSound.setVolume(value)
                    onNotificationActivated: root.notificationActivated(entry)
                }

                Rectangle {
                    id: eventsCard
                    anchors.fill: parent
                    visible: root.view === "events"
                    radius: Theme.radius
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: eventsCard.radius
                        fill: Theme.chip
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Item {
                            id: eventsHeader
                            width: parent.width
                            height: 22

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Eventos"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width * 0.58
                                horizontalAlignment: Text.AlignRight
                                text: root.selectedDayLabel
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            id: eventsHint
                            width: parent.width
                            visible: !calendar.linked
                            text: "Vincula un calendario con el botón G"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }

                        DayEvents {
                            width: parent.width
                            height: parent.height - eventsHeader.height
                                - (eventsHint.visible
                                    ? eventsHint.height + 8 : 0)
                                - addForm.height - 16
                            showCard: false
                            events: root.localDayEvents.concat(
                                calendar.eventsForDay(root.selectedKey))
                            onDeleteRequested: (id) =>
                                LocalEvents.removeEvent(id)
                        }

                        // Agregar un evento local al día seleccionado.
                        Item {
                            width: parent.width
                            height: 30
                            visible: !root.addFormOpen

                            GlassCard {
                                anchors.fill: parent
                                radius: Theme.radius
                                fill: Theme.chip
                                bevel: 4
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "+ Nuevo evento"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.addFormOpen = true
                            }
                        }

                        Column {
                            id: addForm
                            width: parent.width
                            spacing: 6
                            visible: root.addFormOpen

                            Flow {
                                width: parent.width
                                spacing: 6

                                Repeater {
                                    model: [
                                        { label: "🎂 Cumpleaños", yearly: true },
                                        { label: "🤝 Reunión", yearly: false },
                                        { label: "💳 Pago", yearly: false },
                                        { label: "✈️ Viaje", yearly: false },
                                        { label: "🏥 Salud", yearly: false }
                                    ]

                                    delegate: Item {
                                        required property var modelData
                                        width: chipText.implicitWidth + 18
                                        height: 26

                                        GlassCard {
                                            anchors.fill: parent
                                            radius: Theme.radius
                                            fill: Theme.chip
                                            bevel: 4
                                        }

                                        Text {
                                            id: chipText
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                titleInput.text = modelData.label;
                                                root.yearlyChoice = modelData.yearly;
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 6

                                Rectangle {
                                    width: parent.width
                                    height: 30
                                    radius: Theme.radius
                                    color: Theme.chip
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant

                                    TextInput {
                                        id: titleInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment:
                                            TextInput.AlignVCenter
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 12
                                        clip: true

                                        Text {
                                            anchors.verticalCenter:
                                                parent.verticalCenter
                                            visible: titleInput.text.length === 0
                                            text: "Nuevo evento local…"
                                            color: Theme.textDim
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                        }
                                    }
                                }

                            }

                            Item {
                                width: 110
                                height: 30

                                GlassCard {
                                    anchors.fill: parent
                                    radius: Theme.radius
                                    fill: Theme.chip
                                    bevel: 4
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.eventHasTime
                                        ? "🕐 " + root.eventTimeLabel
                                        : "🕐 Hora"
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 12
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: timePicker.visible = true
                                }
                            }

                            Flow {
                                width: parent.width
                                spacing: 6

                                Item {
                                    width: remindText.implicitWidth + 18
                                    height: 26

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: Theme.radius
                                        fill: Theme.chip
                                        hovered: remindHover.hovered
                                        bevel: 4
                                    }

                                    Text {
                                        id: remindText
                                        anchors.centerIn: parent
                                        text: "Aviso: " + root.remindOptions[
                                            root.remindChoice].label
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                    }

                                    HoverHandler {
                                        id: remindHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.remindChoice =
                                            (root.remindChoice + 1)
                                            % root.remindOptions.length
                                    }
                                }

                                Item {
                                    width: yearlyText.implicitWidth + 18
                                    height: 26

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: Theme.radius
                                        fill: Theme.chip
                                        hovered: yearlyHover.hovered
                                        active: root.yearlyChoice
                                        bevel: 4
                                    }

                                    Text {
                                        id: yearlyText
                                        anchors.centerIn: parent
                                        text: "Cada año"
                                        color: root.yearlyChoice
                                            ? Theme.m3OnPrimary : Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                    }

                                    HoverHandler {
                                        id: yearlyHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.yearlyChoice =
                                            !root.yearlyChoice
                                    }
                                }

                                Item {
                                    width: 76
                                    height: 26

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: Theme.radius
                                        fill: Theme.chip
                                        bevel: 4
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Cancelar"
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.addFormOpen = false
                                    }
                                }

                                Item {
                                    width: 76
                                    height: 26
                                    opacity: titleInput.text.trim().length > 0
                                        ? 1 : 0.5

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: Theme.radius
                                        fill: Theme.chipHover
                                        hovered: addHover.hovered
                                        active: true
                                        bevel: 4
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Agregar"
                                        color: Theme.m3OnPrimary
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }

                                    HoverHandler {
                                        id: addHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: titleInput.text.trim()
                                            .length > 0
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            LocalEvents.addEvent(
                                                titleInput.text,
                                                root.selectedKey,
                                                root.eventHasTime
                                                    ? String(root.eventHour).padStart(2, "0")
                                                        + ":"
                                                        + String(root.eventMinute).padStart(2, "0")
                                                    : "",
                                                root.remindOptions[
                                                    root.remindChoice].minutes,
                                                root.yearlyChoice);
                                            titleInput.text = "";
                                            root.addFormOpen = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Selector flotante de hora, estilo Google: dos sliders.
    Item {
        id: timePicker
        anchors.fill: parent
        visible: false
        z: 50

        Rectangle {
            anchors.fill: parent
            color: "#80000000"
            MouseArea {
                anchors.fill: parent
                onClicked: timePicker.visible = false
            }
        }

        Item {
            anchors.centerIn: parent
            width: 300
            height: 260

            GlassCard {
                anchors.fill: parent
                radius: Theme.radius + 6
                fill: Theme.surfaceContainer
                bevel: 8
            }

            Column {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.eventTimeLabel
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 34
                    font.weight: Font.DemiBold
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 18

                    Repeater {
                        model: [
                            { label: "Hora", max: 12, hour: true },
                            { label: "Min", max: 60, hour: false }
                        ]

                        delegate: Column {
                            required property var modelData
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                            }

                            ListView {
                                id: wheel
                                width: 64
                                height: 90
                                clip: true
                                model: modelData.max
                                snapMode: ListView.SnapToItem
                                highlightRangeMode: ListView.StrictlyEnforceRange
                                preferredHighlightBegin: 30
                                preferredHighlightEnd: 60
                                currentIndex: modelData.hour
                                    ? (root.eventHour % 12)
                                    : root.eventMinute
                                onCurrentIndexChanged: {
                                    root.eventHasTime = true;
                                    if (modelData.hour) {
                                        root.eventHour = currentIndex + (root.eventPm ? 12 : 0);
                                    } else {
                                        root.eventMinute = currentIndex;
                                    }
                                }

                                delegate: Text {
                                    required property int index
                                    width: 64
                                    height: 30
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: modelData.hour
                                        ? String(index === 0 ? 12 : index)
                                        : String(index).padStart(2, "0")
                                    color: index === wheel.currentIndex
                                        ? Theme.m3Primary : Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: index === wheel.currentIndex ? 20 : 14
                                    font.weight: index === wheel.currentIndex
                                        ? Font.DemiBold : Font.Normal

                                    TapHandler {
                                        onTapped: wheel.currentIndex = index
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        spacing: 4

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: " "
                            font.pixelSize: 11
                        }

                        Repeater {
                            model: ["a. m.", "p. m."]

                            delegate: Item {
                                required property string modelData
                                width: 56
                                height: 42

                                GlassCard {
                                    anchors.fill: parent
                                    radius: Theme.radius
                                    fill: Theme.chip
                                    active: (modelData === "p. m.") === root.eventPm
                                    bevel: 4
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: (modelData === "p. m.") === root.eventPm
                                        ? Theme.m3OnPrimary : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 12
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.eventHasTime = true;
                                        root.eventPm = modelData === "p. m.";
                                        root.eventHour = (root.eventHour % 12)
                                            + (root.eventPm ? 12 : 0);
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Repeater {
                        model: ["Sin hora", "Listo"]

                        delegate: Item {
                            required property string modelData
                            width: 90
                            height: 30

                            GlassCard {
                                anchors.fill: parent
                                radius: Theme.radius
                                fill: Theme.chip
                                active: modelData === "Listo"
                                bevel: 4
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: modelData === "Listo"
                                    ? Theme.m3OnPrimary : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData === "Sin hora")
                                        root.eventHasTime = false;
                                    else
                                        root.eventHasTime = true;
                                    timePicker.visible = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    CalendarLinkDialog {
        id: linkDialog
        anchors.fill: parent
        calendars: calendar.calendars
        onChanged: calendar.refresh()
        onClosed: root.overlayChanged(false)
    }

    Component.onCompleted: root.updateRange()
}
