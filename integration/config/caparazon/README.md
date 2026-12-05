# Ajustes de la shell (`~/.config/caparazon`)

Instantánea de la configuración de la shell tal como está en la máquina del
autor. No la usa el instalador: `install.sh` no toca `~/.config/caparazon`
para no pisar los ajustes de quien ya la tiene.

Qué hay aquí y de dónde sale:

| Fichero | Para qué sirve |
| --- | --- |
| `dock.json` | Apps ancladas al dock (con su comando y sus pinches). |
| `display.json` | Qué barras y dock se muestran y dónde se anclan. |
| `style.json` | Estilo de color de la shell (`mamba-negra`, `auto`…). |
| `scale.env` | `QT_SCALE_FACTOR` que lee la unidad de systemd. |
| `tray.json` | Estado del bandeja de iconos. |

Fuera a propósito:

- `weather.json`: guarda la latitud y la longitud exactas de casa.
- `update.conf`: rutas absolutas de esta máquina (`repo`, `shell`).
