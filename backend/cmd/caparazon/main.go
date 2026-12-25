// caparazon — CLI unificado de gestión de Caparazón Shell (KDE Plasma 6).
package main

import (
	"bufio"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

const serviceName = "caparazon-shell.service"
const defaultVersion = "0.1.0"

type cliError struct {
	message string
	code    int
}

func (e *cliError) Error() string { return e.message }

func fail(message string, code int) error {
	if code == 0 {
		code = 1
	}
	return &cliError{message: message, code: code}
}

var errStop = errors.New("stop")

const helpText = `Caparazón Shell — CLI de gestión

Uso: caparazon [comando] [argumentos]

Información y diagnóstico
  help, --help, -h           Muestra esta ayuda agrupada
  version, -v, --version     Muestra la versión de Caparazón Shell
  path [shell|config|cache|repo]
                             Muestra las rutas detectadas
  status [--json]            Estado del servicio, shell, tema y fondos
  doctor [--json]            Comprueba binarios, archivos y servicio
  check-update               Comprueba si hay una actualización disponible

Instalación y sistema
  install [args...]          Ejecuta install.sh del repositorio con tus args
  uninstall [--yes|-y] [--purge]
                             Desinstala Caparazón Shell (alias: goodbye, remove)
  goodbye [--yes|-y] [--purge]
                             Alias de uninstall; --purge borra tu configuración
  update                     Actualiza el repo y reinstala la shell
  restart | reload           Reinicia caparazon-shell.service
  start | stop | quit        Arranca o detiene el servicio (quit = stop)
  logs [--lines N] [--follow]
                             Muestra el registro del servicio
  repair                     Ejecuta scripts/caparazon-repair

Sesión y escritorio
  lock                       Bloquea la sesión
  suspend                    Suspende el equipo
  screen [on|off]            Enciende o apaga las pantallas (DPMS)
  brightness [0-100 | +/-delta | -s | -r | -l]
                             Consulta, guarda, restaura o cambia el brillo
  screenshot [full|window|region]
                             Hace una captura de pantalla
  record start|stop|pause|resume|status|settings|set <clave> <valor>
                             Controla la grabación de pantalla
  nightlight [soft|medium|strong|off|status]
                             Controla la luz nocturna
  power-profile [status|<perfil>]
                             Consulta o cambia el perfil de energía
  colorpicker                Abre el selector de color de KDE
  run <comando>              Abre menús, panel, captura o bloqueo
  toggle <menú|panel|power>  Alterna un menú de la shell

Menús, IPC y compositor
  menu [toggle|open|close]   Controla el menú central (por defecto toggle)
  panel [categoría|toggle|close]
                             Abre el menú secundario en una categoría
                             (rapidas, barra-dock, calendario, musica,
                             fondos, sistema, escritorio, configs)
  power [toggle|open|close]  Controla el menú de sesión
  ipc <args...>              Pasa argumentos a caparazon-shell-ipc
  wm <args...>               Pasa argumentos a caparazon-wm

Apariencia y contenido
  style [show|list]          Muestra el estilo actual o estilos/perfiles
  style palette <id>         Cambia el estilo de color (alias: style set)
  style profile <id>         Cambia el perfil visual
  style source accent|wallpaper
  style auto on|off          Activa o desactiva el estilo automático
  wallpaper [status]         Muestra la configuración de fondos
  wallpaper list [--json]    Lista los fondos disponibles
  wallpaper <archivo> [--scheme <esquema>]
      [--transition fade|zoom|slide] [--transition-ms N]
      [--ken-burns on|off] [--no-colors] [--no-enable] [--no-restart]
  wallpaper set <archivo> [opciones]
  wallpaper extract <archivo>

Variables de entorno
  CAPARAZON_REPO                 Ruta al repositorio de Caparazón Shell
  XDG_CONFIG_HOME, XDG_CACHE_HOME, XDG_DATA_HOME
  CAPARAZON_NO_SYSTEMCTL=1         Evita ejecutar systemctl --user (pruebas)

Ejemplos
  caparazon status --json
  caparazon style palette oled --no-restart
  caparazon wallpaper set ~/Pictures/fondo.png --transition fade --no-restart
`

func main() {
	os.Exit(runCLI(os.Args[1:]))
}

func runCLI(args []string) int {
	err := dispatch(args)
	if err == nil {
		return 0
	}
	var ce *cliError
	if errors.As(err, &ce) {
		if ce.message != "" {
			fmt.Fprintf(os.Stderr, "Error: %s\n", ce.message)
		}
		if ce.code > 0 {
			return ce.code
		}
		return 1
	}
	fmt.Fprintf(os.Stderr, "Error: %v\n", err)
	return 1
}

func dispatch(args []string) error {
	if len(args) == 0 {
		return cmdHelp(nil)
	}
	head, rest := args[0], args[1:]
	switch head {
	case "-h", "--help", "help":
		return cmdHelp(rest)
	case "-v", "--version", "version":
		return cmdVersion(rest)
	case "restart":
		return cmdService("restart", rest)
	case "reload":
		return cmdService("reload", rest)
	case "start":
		return cmdService("start", rest)
	case "stop", "quit":
		return cmdService(head, rest)
	case "path":
		return cmdPath(rest)
	case "status":
		return cmdStatus(rest)
	case "doctor":
		return cmdDoctor(rest)
	case "install":
		return cmdInstall(rest)
	case "uninstall", "goodbye", "remove":
		return cmdUninstall(rest)
	case "update":
		return cmdUpdate(rest)
	case "logs":
		return cmdLogs(rest)
	case "repair":
		return cmdRepair(rest)
	case "lock":
		return cmdLock(rest)
	case "suspend":
		return cmdSuspend(rest)
	case "screen":
		return cmdScreen(rest)
	case "brightness":
		return cmdBrightness(rest)
	case "screenshot":
		return cmdScreenshot(rest)
	case "record":
		return cmdRecord(rest)
	case "nightlight":
		return cmdNightlight(rest)
	case "power-profile":
		return cmdPowerProfile(rest)
	case "colorpicker":
		return cmdColorPicker(rest)
	case "run":
		return cmdRun(rest)
	case "toggle":
		return cmdToggle(rest)
	case "menu":
		return cmdMenu(rest)
	case "panel":
		return cmdPanel(rest)
	case "power":
		return cmdPower(rest)
	case "ipc":
		return cmdIpc(rest)
	case "wm":
		return cmdWm(rest)
	case "style":
		return cmdStyle(rest)
	case "wallpaper":
		return cmdWallpaper(rest)
	case "check-update":
		return cmdCheckUpdate(rest)
	default:
		return fail(fmt.Sprintf("Comando desconocido: %s. Ejecuta «caparazon help» para ver la ayuda.", head), 2)
	}
}

// --- rutas ------------------------------------------------------------------

func configDir() string { return filepath.Join(kdeutil.ConfigHome(), "caparazon") }
func cacheDir() string  { return filepath.Join(kdeutil.CacheHome(), "caparazon") }

func updateConfPath() string { return filepath.Join(configDir(), "update.conf") }
func stylePath() string      { return filepath.Join(configDir(), "style.json") }
func wallpaperPath() string  { return filepath.Join(configDir(), "wallpaper.json") }

func readJSONObject(path, label string) (map[string]any, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, fail(fmt.Sprintf("No se pudo leer %s (%s): %v", label, path, err), 1)
	}
	var data map[string]any
	if err := json.Unmarshal(raw, &data); err != nil {
		return nil, fail(fmt.Sprintf("%s no contiene JSON válido (%s): %v", label, path, err), 1)
	}
	if data == nil {
		return nil, fail(fmt.Sprintf("%s debe ser un objeto JSON (%s).", label, path), 1)
	}
	return data, nil
}

func writeJSONFile(path string, payload any) error {
	raw, err := json.MarshalIndent(payload, "", "  ")
	if err != nil {
		return fail(fmt.Sprintf("No se pudo escribir %s: %v", path, err), 1)
	}
	raw = append(raw, '\n')
	if err := kdeutil.AtomicWrite(path, raw, 0o644); err != nil {
		return fail(fmt.Sprintf("No se pudo escribir %s: %v", path, err), 1)
	}
	return nil
}

func removeFlag(args []string, flag string) ([]string, bool) {
	found := false
	remaining := []string{}
	for _, arg := range args {
		if arg == flag {
			found = true
		} else {
			remaining = append(remaining, arg)
		}
	}
	return remaining, found
}

func parseBoolFlag(value, option string) (bool, error) {
	switch strings.ToLower(strings.TrimSpace(value)) {
	case "on", "true", "1", "si", "sí", "yes", "activar", "activado":
		return true, nil
	case "off", "false", "0", "no", "desactivar", "desactivado":
		return false, nil
	default:
		return false, fail(fmt.Sprintf("Valor inválido para %s: %q (usa on u off).", option, value), 2)
	}
}

func readLine() string {
	reader := bufio.NewReader(os.Stdin)
	line, _ := reader.ReadString('\n')
	return strings.TrimSpace(line)
}
