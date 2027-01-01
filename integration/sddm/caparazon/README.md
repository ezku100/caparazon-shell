# Tema de login Caparazón (SDDM / Plasma Login Manager)

Login con la misma cara que la pantalla de bloqueo, sin música: reloj
apilado gigante (hora blanca, minutos en acento), fecha, frase del día
y tarjeta de acceso con el estilo activo de la shell.

## Estilo persistente

SDDM corre como usuario `sddm` antes del login y no puede leer tu
home. Por eso la shell escribe `state.json` (estilo + paleta) y
`background.jpg` (fondo de bloqueo reducido) dentro de esta carpeta
del tema cada que cambias estilo o acento. Para que pueda, el
instalador deja la carpeta del tema con grupo compartido y escritura
para tu usuario:

    sudo chgrp -R "$(id -gn)" /usr/share/sddm/themes/caparazon
    sudo chmod -R g+w /usr/share/sddm/themes/caparazon

Si estás en Cristal y reinicias, SDDM amanece en Cristal.

## Instalación manual

    sudo cp -r integration/sddm/caparazon /usr/share/sddm/themes/caparazon
    sudo chgrp -R "$(id -gn)" /usr/share/sddm/themes/caparazon
    sudo chmod -R g+w /usr/share/sddm/themes/caparazon
    printf "[Theme]\nCurrent=caparazon\n" | sudo tee /etc/sddm.conf.d/caparazon.conf

## Reversión

    sudo rm /etc/sddm.conf.d/caparazon.conf
    sudo rm -rf /usr/share/sddm/themes/caparazon

## Plasma Login Manager (plasmalogin)

En Soplos y Debian nuevo el display manager es Plasma Login Manager,
no SDDM. Verificado en la PC de Ezku: su greeter
(`/usr/lib/x86_64-linux-gnu/libexec/plasma-login-greeter`) trae el QML
incrustado en el binario (`qrc:/qt/qml/org/kde/plasma/login/Main.qml`)
y **no carga temas look-and-feel ni el LockScreen.qml de
kscreenlocker**, así que nuestro diseño de bloqueo no se puede aplicar
al login todavía. Lo sincronizable hoy es el fondo del greeter en
`/etc/plasmalogin.conf` (`[Greeter][Wallpaper]`), que `install.sh`
copia desde tu imagen de bloqueo si hay sudo. El tema SDDM de esta
carpeta queda como compatibilidad para distros con SDDM, con el mismo
diseño y estilo persistente vía `state.json`.
