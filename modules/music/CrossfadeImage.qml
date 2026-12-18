import QtQuick

/*
  Imagen con fundido cruzado al cambiar de fuente.

  Mantiene la portada anterior debajo mientras la nueva carga y la nueva entra
  con un leve acercamiento; así el cambio de pista no parpadea ni deja un
  hueco del fondo.
*/
Item {
    id: cf

    property string source: ""
    property int decodeSize: 256
    property int duration: 480
    signal failed(string url)

    readonly property bool hasImage: frontImage.status === Image.Ready
        || backSource !== ""
    property string frontSource: ""
    property string backSource: ""
    property bool animating: true
    property bool completed: false

    function show(url) {
        if (url === frontSource)
            return;
        if (frontImage.status === Image.Ready)
            backSource = frontSource;
        animating = false;
        frontImage.enter = 0;
        animating = true;
        frontSource = url;
    }

    onSourceChanged: if (completed) show(source)
    Component.onCompleted: {
        show(source);
        completed = true;
    }

    Image {
        anchors.fill: parent
        source: cf.backSource
        sourceSize.width: cf.decodeSize
        sourceSize.height: cf.decodeSize
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
        cache: false
        visible: cf.backSource !== ""
    }

    Image {
        id: frontImage
        anchors.fill: parent
        source: cf.frontSource
        sourceSize.width: cf.decodeSize
        sourceSize.height: cf.decodeSize
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
        cache: false
        visible: status === Image.Ready

        property real enter: 0
        opacity: enter
        scale: 1.06 - 0.06 * enter

        Behavior on enter {
            enabled: cf.animating
            NumberAnimation {
                duration: cf.duration
                easing.type: Easing.OutCubic
            }
        }

        onStatusChanged: {
            if (status === Image.Ready)
                frontImage.enter = 1;
            else if (status === Image.Error)
                cf.failed(source);
        }
    }
}
