#!/usr/bin/env bash
# Instalacion rapida de Caparazon Shell: todo en uno.
#
# Detecta tu distro, instala solo las dependencias que faltan, clona el
# repo en ~/Proyectos/caparazon-shell (o lo actualiza si ya existe) y
# corre el mismo ./install.sh de la instalacion manual. El resultado es
# identico al manual: el actualizador integrado sigue funcionando porque
# el clon persistente queda en su sitio de siempre.
#
# Uso:  curl -fsSL https://raw.githubusercontent.com/ezku100/caparazon-shell/main/get.sh | bash
set -euo pipefail

REPO_URL="https://github.com/ezku100/caparazon-shell.git"
DEST="$HOME/Proyectos/caparazon-shell"

if [ -f "$HOME/.config/caparazon/update.conf" ]; then
    existing=$(sed -n "s/^repo=//p" "$HOME/.config/caparazon/update.conf" | head -n 1)
    [ -n "$existing" ] && DEST="$existing"
fi

. /etc/os-release
echo "==> Caparazon Shell: instalacion rapida en $PRETTY_NAME"

# Distros sin soporte: parar con un mensaje claro antes de tocar apt,
# en vez de fallar con dependencias insatisfechas.
unsupported() {
    echo "" >&2
    echo "Caparazon Shell no esta soportada en $PRETTY_NAME." >&2
    echo "$1" >&2
    echo "" >&2
    echo "Distros recomendadas: Kubuntu 26.04 LTS, Fedora KDE, CachyOS" >&2
    echo "o Debian testing / Soplos Linux." >&2
    exit 1
}

MINT_EXPERIMENTAL=0
if [ "$ID" = "linuxmint" ]; then
    case "${VERSION_ID:-}" in
        27|27.*)
            echo "" >&2
            echo "==============================================================" >&2
            echo "  EXPERIMENTAL: Linux Mint 27" >&2
            echo "==============================================================" >&2
            echo "  Mint trae Cinnamon de fabrica y Caparazon Shell es para" >&2
            echo "  KDE Plasma 6: puede que necesites instalar KDE encima." >&2
            echo "  El repositorio Dux Labs se fuerza a mano al canal de" >&2
            echo "  Ubuntu 26.04 (resolute), porque Mint usa otro codename." >&2
            echo "  Puede romperse en actualizaciones y NO hay soporte" >&2
            echo "  garantizado. Sigues bajo tu propio riesgo." >&2
            echo "==============================================================" >&2
            if [ ! -r /dev/tty ]; then
                echo "Sin terminal interactiva no se puede confirmar. Abortando." >&2
                exit 1
            fi
            printf "Escribe SI para continuar: " >&2
            read -r respuesta < /dev/tty
            if [ "$respuesta" != "SI" ]; then
                echo "Cancelado." >&2
                exit 1
            fi
            MINT_EXPERIMENTAL=1
            ;;
        *)
            unsupported "Linux Mint anterior a 27 trae Cinnamon (o un Plasma viejo) y una version de Qt insuficiente para la shell, por eso no tiene soporte. Mint 27 es experimental."
            ;;
    esac
fi

case "$ID" in
    ubuntu|kubuntu)
        case "${VERSION_ID:-}" in
            2[0-5].*|26.0[0-3]*)
                unsupported "Esta version de Ubuntu/Kubuntu es demasiado vieja: hace falta 26.04 LTS o mas nueva (Plasma 6 y Qt recientes)."
                ;;
        esac
        ;;
    debian)
        case "${VERSION_CODENAME:-}" in
            bullseye|bookworm|trixie)
                unsupported "Debian estable trae un Qt demasiado viejo para la shell: hace falta Debian testing o una derivada basada en testing, como Soplos Linux."
                ;;
        esac
        ;;
esac

install_flatpak_recorder() {
    if command -v flatpak >/dev/null 2>&1; then
        flatpak remote-add --user --if-not-exists flathub \
            https://dl.flathub.org/repo/flathub.flatpakrepo || true
        flatpak install --user -y flathub \
            com.dec05eba.gpu_screen_recorder || true
    fi
}

case " $ID $ID_LIKE " in
    *" debian "*|*" ubuntu "*)
        if ! command -v matugen >/dev/null 2>&1; then
            echo "==> Anadiendo el repositorio de Dux Labs (matugen)"
            if [ "$MINT_EXPERIMENTAL" = "1" ]; then
                # Mint 27 experimental: Dux Labs forzado al canal resolute
                # (Ubuntu 26.04), su base, con la llave del PPA.
                sudo install -dm755 /etc/apt/keyrings
                curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x6354D7C7146C2DD8F98892895ABFA2A5F21E824E" \
                    | gpg --dearmor | sudo tee /etc/apt/keyrings/duxlabs-dux-repo.gpg >/dev/null
                echo "deb [signed-by=/etc/apt/keyrings/duxlabs-dux-repo.gpg] https://ppa.launchpadcontent.net/duxlabs/dux-repo/ubuntu resolute main" \
                    | sudo tee /etc/apt/sources.list.d/duxlabs-dux-repo.list >/dev/null
            elif [ "$ID" = "ubuntu" ] || [ "$ID" = "kubuntu" ]; then
                sudo add-apt-repository -y universe || true
                sudo add-apt-repository -y ppa:duxlabs/dux-repo
            else
                channel="Debian_Testing"
                case "${VERSION_CODENAME:-}" in
                    sid|unstable) channel="Debian_Unstable" ;;
                esac
                sudo install -dm755 /etc/apt/keyrings
                curl -fsSL "https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/$channel/Release.key" \
                    | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
                echo "deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/$channel/ /" \
                    | sudo tee /etc/apt/sources.list.d/dux-repo.list >/dev/null
            fi
        fi
        sudo apt update
        sudo apt install -y \
            quickshell \
            qml6-module-qtquick-effects qml6-module-qtquick-layouts qml6-module-qtquick-shapes \
            qdbus-qt6 dbus-bin libglib2.0-bin libkscreen-bin libkf6config-bin libkf6service-bin \
            wl-clipboard python3 python3-dateutil python3-gi matugen \
            inotify-tools util-linux git curl xdg-utils xdg-user-dirs procps \
            ddcutil cava mpv flatpak \
            network-manager bluez pipewire wireplumber \
            fonts-noto-core fonts-noto-cjk
        ;;
    *" arch "*|*" cachyos "*)
        sudo pacman -S --needed --noconfirm \
            quickshell qt6-declarative \
            dbus glib2 wl-clipboard \
            python python-dateutil python-gobject \
            matugen inotify-tools util-linux git curl \
            xdg-utils xdg-user-dirs procps-ng \
            ddcutil cava mpv flatpak \
            networkmanager bluez pipewire pipewire-pulse wireplumber \
            noto-fonts noto-fonts-cjk
        ;;
    *" fedora "*)
        # El quickshell oficial de Fedora (0.2.x) no carga la shell:
        # hace falta el 0.3+ del COPR avengemedia/danklinux, que tambien
        # aporta matugen.
        echo "==> Habilitando COPR avengemedia/danklinux (quickshell 0.3+ y matugen)"
        sudo dnf -y copr enable avengemedia/danklinux
        sudo dnf -y install \
            quickshell matugen \
            qt6-qtdeclarative kf6-kconfig kf6-kservice libkscreen \
            wl-clipboard python3 python3-dateutil python3-gobject \
            inotify-tools util-linux git curl xdg-utils xdg-user-dirs procps-ng \
            ddcutil cava mpv flatpak \
            NetworkManager bluez pipewire wireplumber \
            google-noto-sans-fonts google-noto-sans-cjk-fonts \
            dbus-tools glib2
        # Fedora no trae qdbus6: enlace local a qdbus-qt6.
        if ! command -v qdbus6 >/dev/null 2>&1 && command -v qdbus-qt6 >/dev/null 2>&1; then
            mkdir -p "$HOME/.local/bin"
            ln -sf "$(command -v qdbus-qt6)" "$HOME/.local/bin/qdbus6"
        fi
        ;;
    *)
        echo "Distro no reconocida ($ID). Instala las dependencias a mano" >&2
        echo "segun el README y corre ./install.sh desde el clon." >&2
        exit 1
        ;;
esac

install_flatpak_recorder

if [ -d "$DEST/.git" ]; then
    echo "==> Actualizando el clon existente en $DEST"
    git -C "$DEST" pull --ff-only || true
else
    echo "==> Clonando en $DEST"
    mkdir -p "$(dirname "$DEST")"
    git clone "$REPO_URL" "$DEST"
fi

echo "==> Instalando Caparazon Shell"
cd "$DEST"
./install.sh
echo "==> Listo. La shell se actualiza sola desde su propio boton de"
echo "    actualizacion, igual que en la instalacion manual."
