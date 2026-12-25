import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../../theme/StyleProfiles.js" as StyleProfiles

/*
  Selector de estilos visuales de Caparazón Shell.

  Muestra todos los perfiles de StyleProfiles.js (Caparazón, los 7 de inspiración
  Ambxst y Lithic, Material, Adwaita y Fluent) en una cuadrícula de tarjetas
  compactas. Cada tarjeta enseña una vista previa real con StyledSurface
  (popup, barra, dock y chips) usando el perfil de esa tarjeta, sin cambiar el
  tema activo. Al pulsar se aplica el perfil sin tocar la paleta ni la forma
  del shell (que se eligen en las pestañas Paleta y Forma).

  Todo sale del módulo de tema y de components/StyledSurface: sin colores
  hardcodeados ni controles de Qt.
*/
ColumnLayout {
    id: styleProfilesPanel

    spacing: 8

    readonly property var profileList: StyleProfiles.profiles()
    property string hoveredId: ""

    function descriptionFor(id) {
        const info = StyleProfiles.profile(StyleProfiles.normalizeId(id));
        return info && info.description ? String(info.description) : "";
    }

    GridLayout {
        id: profileGrid

        Layout.fillWidth: true
        // 12 perfiles en 3 filas de 4: tarjetas más anchas y legibles que
        // en una rejilla de 5 columnas, sin filas huérfanas.
        columns: 4
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: styleProfilesPanel.profileList

            delegate: Rectangle {
                id: profileCard

                required property var modelData

                readonly property bool current:
                    ThemeStyle.profile === profileCard.modelData.id

                Layout.fillWidth: true
                Layout.preferredHeight: 96
                radius: Theme.radiusSmall
                color: profileCard.current
                    ? Theme.m3Primary
                    : (cardHover.hovered
                        ? Theme.chipHover
                        : Theme.chip)
                border.width: profileCard.current ? 2 : 1
                border.color: profileCard.current
                    ? Theme.m3Primary
                    : (cardHover.hovered
                        ? Theme.m3Outline
                        : Theme.m3OutlineVariant)

                Behavior on color {
                    ColorAnimation { duration: Theme.durFast }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4

                    StyledSurface {
                        id: preview

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 48
                        profileId: profileCard.modelData.id
                        variant: "popup"
                        radius: -1
                        showBorder: true

                        Item {
                            anchors.fill: parent
                            anchors.margins: 6

                            StyledSurface {
                                id: barSample

                                anchors {
                                    top: parent.top
                                    left: parent.left
                                }
                                width: parent.width * 0.74
                                height: 9
                                profileId: profileCard.modelData.id
                                variant: "bar"
                                radius: -1
                            }

                            Item {
                                id: chipSamples

                                anchors {
                                    top: barSample.bottom
                                    left: parent.left
                                    right: parent.right
                                    topMargin: 4
                                }
                                height: 11

                                StyledSurface {
                                    anchors {
                                        top: parent.top
                                        bottom: parent.bottom
                                        left: parent.left
                                    }
                                    width: parent.width * 0.44
                                    profileId: profileCard.modelData.id
                                    variant: "chip"
                                    radius: -1
                                }

                                StyledSurface {
                                    anchors {
                                        top: parent.top
                                        bottom: parent.bottom
                                        left: parent.left
                                        leftMargin: parent.width * 0.50
                                    }
                                    width: parent.width * 0.24
                                    profileId: profileCard.modelData.id
                                    variant: "chip"
                                    radius: -1
                                }
                            }

                            StyledSurface {
                                anchors {
                                    bottom: parent.bottom
                                    horizontalCenter: parent.horizontalCenter
                                }
                                width: parent.width * 0.58
                                height: 13
                                profileId: profileCard.modelData.id
                                variant: "dock"
                                radius: -1
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: profileCard.modelData.kanji
                            color: profileCard.current
                                ? Theme.m3OnPrimary
                                : Theme.text
                            font.family: Theme.fontJP
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: profileCard.modelData.name
                            color: profileCard.current
                                ? Theme.m3OnPrimary
                                : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: profileCard.current
                                ? Font.DemiBold
                                : Font.Normal
                            elide: Text.ElideRight
                        }
                    }
                }

                HoverHandler {
                    id: cardHover
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered) {
                            styleProfilesPanel.hoveredId =
                                profileCard.modelData.id;
                        } else if (styleProfilesPanel.hoveredId
                                === profileCard.modelData.id) {
                            styleProfilesPanel.hoveredId = "";
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        // El estilo visual es independiente de la paleta y
                        // de la forma: no debe cambiar ninguna de las dos.
                        ThemeStyle.setAutoStyle(false);
                        ThemeStyle.setProfile(profileCard.modelData.id);
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        text: styleProfilesPanel.descriptionFor(
            styleProfilesPanel.hoveredId !== ""
                ? styleProfilesPanel.hoveredId
                : ThemeStyle.profile)
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 10
        wrapMode: Text.WordWrap
        elide: Text.ElideRight
        maximumLineCount: 3
    }
}
