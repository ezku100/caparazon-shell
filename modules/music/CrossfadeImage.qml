import QtQuick

/*
  Imagen con fundido cruzado al cambiar de fuente.

  Dentro hay dos lienzos: el frontal, que muestra el arte actual, y el de
  atrás, que carga el siguiente. El frontal no se toca hasta que el arte
  nuevo está listo, así la carátula nunca se queda en negro; cuando llega,
  entra encima con un leve acercamiento y después los dos cambian de papel
  para el siguiente cambio de pista.

  Antes el arte anterior se copiaba a una segunda imagen que tenía que
  volver a cargarlo: entre una cosa y otra no había nada dibujado y la
  carátula parpadeaba en cada cambio de pista.
*/

Item {
    id: cf

    property string source: ""
    property int decodeSize: 256
    property int duration: 480
    signal failed(string url)

    // Hay arte en pantalla si lo ha cargado el frontal o el que entra.
    readonly property bool hasImage: front.status === Image.Ready
        || back.status === Image.Ready

    // El frontal muestra el arte actual; el de atrás carga el siguiente.
    property Image front: imageA
    property Image back: imageB
    property bool completed: false

    // Carga un arte nuevo sin quitar el que hay en pantalla.
    function show(url) {
        if (url === front.source)
            return;
        if (url === "") {
            fadeOut.start();
            return;
        }
        // Si entraba un arte a medias se cancela: el que está delante
        // sigue en pantalla y el nuevo vuelve a empezar desde cero.
        fadeIn.stop();
        back.enter = 0;
        back.source = url;
        back.visible = true;
    }

    // El arte de atrás ya está decodificado: puede entrar.
    function ready(img) {
        if (img === back)
            fadeIn.start();
    }

    // El arte nuevo ya es el principal y el viejo queda libre para el
    // siguiente cambio.
    function swap() {
        const previous = front;
        front = back;
        back = previous;
        back.source = "";
        back.enter = 0;
    }

    onSourceChanged: if (completed) show(source)

    Component.onCompleted: {
        show(source);
        completed = true;
    }

    // Entrada: el arte nuevo se funde sobre el anterior con un leve
    // acercamiento.
    SequentialAnimation {
        id: fadeIn
        ScriptAction {
            script: fadeAnim.target = cf.back
        }
        NumberAnimation {
            id: fadeAnim
            property: "enter"
            from: 0
            to: 1
            duration: cf.duration
            easing.type: Easing.OutQuart
        }
        ScriptAction {
            script: cf.swap()
        }
    }

    // Salida: sin carátula el arte actual se desvanece y se suelta.
    SequentialAnimation {
        id: fadeOut
        ScriptAction {
            script: fadeOutAnim.target = cf.front
        }
        NumberAnimation {
            id: fadeOutAnim
            property: "enter"
            from: 1
            to: 0
            duration: cf.duration
            easing.type: Easing.OutQuart
        }
        ScriptAction {
            script: cf.front.source = ""
        }
    }

    Image {
        id: imageA
        anchors.fill: parent
        sourceSize.width: cf.decodeSize
        sourceSize.height: cf.decodeSize
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
        cache: false

        // 0 = transparente, 1 = opaco. Lo animan la entrada y la salida.
        property real enter: 0
        opacity: enter
        scale: 1.06 - 0.06 * enter
        visible: status === Image.Ready
        // El arte que entra se dibuja encima del actual para que la
        // mezcla se vea de verdad.
        z: cf.back === imageA ? 1 : 0

        onStatusChanged: {
            if (status === Image.Error)
                cf.failed(source);
            else if (status === Image.Ready)
                cf.ready(imageA);
        }
    }

    Image {
        id: imageB
        anchors.fill: parent
        sourceSize.width: cf.decodeSize
        sourceSize.height: cf.decodeSize
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
        cache: false

        property real enter: 0
        opacity: enter
        scale: 1.06 - 0.06 * enter
        visible: status === Image.Ready
        z: cf.back === imageB ? 1 : 0

        onStatusChanged: {
            if (status === Image.Error)
                cf.failed(source);
            else if (status === Image.Ready)
                cf.ready(imageB);
        }
    }
}
