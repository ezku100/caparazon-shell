// caparazon-wm — CLI de integración de Caparazón Shell.
// En KDE habla con KWin/KScreen/KConfig; en niri delega en el puente
// integration/bin/caparazon-wm.py para conservar su soporte completo.
package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

const usage = "uso: caparazon-wm {detect|active-output|primary-output|monitors|" +
	"workspaces|watch-workspaces|windows|watch-windows|" +
	"window-action|workspace-switch|power-profile|brightness|nightlight|screenshot|" +
	"record|open|icon-theme|app-theme|cursor-theme|keyboard-layout|" +
	"window-style|window-behavior|theme|kde-theme-sync|logout} [args]\n"

func main() {
	os.Exit(run(os.Args[1:]))
}

func run(args []string) int {
	if len(args) == 0 {
		fmt.Fprint(os.Stderr, usage)
		return 2
	}
	if isNiriRuntime() {
		if code, ok := delegateNiri(args); ok {
			return code
		}
		fmt.Fprintln(os.Stderr, "caparazon-wm: falta integration/bin/caparazon-wm.py para la sesión niri")
		return 1
	}
	cmd, rest := args[0], args[1:]
	switch cmd {
	case "detect":
		fmt.Println("kwin")
		return 0
	case "active-output":
		fmt.Println(activeOutput())
		return 0
	case "primary-output":
		fmt.Println(primaryOutput())
		return 0
	case "monitors":
		if len(rest) == 0 {
			kdeutil.PrintJSON(monitorState())
			return 0
		}
		if rest[0] == "--apply" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm monitors --apply <json>")
				return 2
			}
			return monitorApply(rest[1])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm monitors [--apply <json>]")
		return 2
	case "workspaces":
		kdeutil.PrintJSON(workspacesState())
		return 0
	case "watch-workspaces":
		return watchWorkspaces()
	case "windows":
		kdeutil.PrintJSON(windowsState())
		return 0
	case "watch-windows":
		return watchWindows()
	case "window-action":
		if len(rest) < 1 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-wm window-action <active> [candidatos...]")
			return 2
		}
		return windowAction(rest[0], rest[1:])
	case "workspace-switch":
		if len(rest) < 1 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-wm workspace-switch <indice-1-based>")
			return 2
		}
		index, err := strconv.Atoi(rest[0])
		if err != nil {
			fmt.Fprintln(os.Stderr, "workspace-switch: índice inválido")
			return 2
		}
		return workspaceSwitch(index)
	case "power-profile":
		if len(rest) == 0 {
			kdeutil.PrintJSON(powerProfileState())
			return 0
		}
		if rest[0] == "--set" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm power-profile --set <perfil>")
				return 2
			}
			return powerProfileApply(rest[1])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm power-profile [--set <perfil>]")
		return 2
	case "brightness":
		if len(rest) == 0 {
			kdeutil.PrintJSON(brightnessState().toMap())
			return 0
		}
		if rest[0] == "--set" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm brightness --set <0-100>")
				return 2
			}
			return brightnessApply(rest[1])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm brightness [--set <0-100>]")
		return 2
	case "nightlight":
		if len(rest) == 0 {
			kdeutil.PrintJSON(nightlightState())
			return 0
		}
		if rest[0] == "--level" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm nightlight [--level soft|medium|strong|--off]")
				return 2
			}
			return nightlightApply(rest[1])
		}
		if rest[0] == "--off" {
			return nightlightOff()
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm nightlight [--level soft|medium|strong|--off]")
		return 2
	case "screenshot":
		if len(rest) > 1 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-wm screenshot [full|window|region]")
			return 2
		}
		mode := "full"
		if len(rest) == 1 {
			mode = rest[0]
		}
		return screenshot(mode)
	case "open":
		if len(rest) != 1 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-wm open <ruta>")
			return 2
		}
		return openPath(rest[0])
	case "record":
		if len(rest) == 0 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-wm record start|stop|pause|resume|status|settings|set <clave> <valor>")
			return 2
		}
		switch rest[0] {
		case "start":
			return recordStart()
		case "stop":
			return recordStop()
		case "pause":
			return recordPause()
		case "resume":
			return recordResume()
		case "status":
			return recordStatus()
		case "settings":
			return recordSettings()
		case "set":
			if len(rest) < 3 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm record set <clave> <valor>")
				return 2
			}
			return recordSet(rest[1], rest[2])
		default:
			fmt.Fprintln(os.Stderr, "uso: caparazon-wm record start|stop|pause|resume|status|settings|set <clave> <valor>")
			return 2
		}
	case "icon-theme":
		if len(rest) == 0 {
			kdeutil.PrintJSON(iconThemeState())
			return 0
		}
		if rest[0] == "--set" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm icon-theme --set <tema>")
				return 2
			}
			return iconThemeApply(rest[1])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm icon-theme [--set <tema>]")
		return 2
	case "app-theme":
		if len(rest) == 0 {
			kdeutil.PrintJSON(appThemeState())
			return 0
		}
		if rest[0] == "--set" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm app-theme --set <token>")
				return 2
			}
			fmt.Fprintln(os.Stderr, "app-theme: en KDE Plasma la apariencia de las apps la gestiona el escritorio")
			return 1
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm app-theme [--set <token>]")
		return 2
	case "cursor-theme":
		if len(rest) == 0 {
			kdeutil.PrintJSON(cursorThemeState())
			return 0
		}
		if rest[0] == "--set" {
			if len(rest) < 2 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm cursor-theme --set <tema>")
				return 2
			}
			return cursorThemeApply(rest[1])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm cursor-theme [--set <tema>]")
		return 2
	case "keyboard-layout":
		if len(rest) == 0 {
			kdeutil.PrintJSON(keyboardLayoutState())
			return 0
		}
		if rest[0] == "--set" {
			if len(rest) < 2 || len(rest) > 3 {
				fmt.Fprintln(os.Stderr, "uso: caparazon-wm keyboard-layout --set <layout> [variant]")
				return 2
			}
			variant := ""
			if len(rest) == 3 {
				variant = rest[2]
			}
			return keyboardLayoutApply(rest[1], variant)
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm keyboard-layout [--set <layout> [variant]]")
		return 2
	case "window-style":
		if len(rest) == 0 {
			kdeutil.PrintJSON(windowStyleState())
			return 0
		}
		if rest[0] == "--set" {
			return windowStyleApply(rest[1:])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm window-style [--set clave=valor...]")
		return 2
	case "window-behavior":
		if len(rest) == 0 {
			kdeutil.PrintJSON(windowBehaviorState())
			return 0
		}
		if rest[0] == "--set" {
			return windowBehaviorApply(rest[1:])
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm window-behavior [--set clave=valor...]")
		return 2
	case "theme":
		if len(rest) == 1 && rest[0] == "status" {
			fmt.Println(themeStatus())
			return 0
		}
		fmt.Fprintln(os.Stderr, "uso: caparazon-wm theme status")
		return 2
	case "kde-theme-sync":
		return kdeThemeSync()
	case "logout":
		return logout()
	default:
		fmt.Fprintf(os.Stderr, "comando desconocido: %s\n", cmd)
		return 2
	}
}

func isNiriRuntime() bool {
	if strings.EqualFold(strings.TrimSpace(os.Getenv("CAPARAZON_COMPOSITOR")), "niri") {
		return true
	}
	socket := strings.TrimSpace(os.Getenv("NIRI_SOCKET"))
	if socket == "" {
		return false
	}
	info, err := os.Stat(socket)
	return err == nil && info.Mode()&os.ModeSocket != 0
}

func niriWMHelper() string {
	if explicit := strings.TrimSpace(os.Getenv("CAPARAZON_WM_PY")); explicit != "" {
		if info, err := os.Stat(explicit); err == nil && !info.IsDir() {
			return explicit
		}
	}
	var roots []string
	if root := repoRootFromExecutable(); root != "" {
		roots = append(roots, root)
	}
	if cwd, err := os.Getwd(); err == nil {
		roots = append(roots, cwd)
	}
	roots = append(roots, shellRootCandidates()...)
	roots = append(roots, filepath.Join(kdeutil.Home(), ".local", "share", "caparazon-shell"))
	for _, root := range roots {
		path := filepath.Join(root, "integration", "bin", "caparazon-wm.py")
		if info, err := os.Stat(path); err == nil && !info.IsDir() {
			return path
		}
	}
	return ""
}

func delegateNiri(args []string) (int, bool) {
	script := niriWMHelper()
	if script == "" {
		return 0, false
	}
	python, err := exec.LookPath("python3")
	if err != nil {
		fmt.Fprintln(os.Stderr, "caparazon-wm: falta python3 para el puente de niri")
		return 1, true
	}
	command := exec.Command(python, append([]string{script}, args...)...)
	command.Stdin = os.Stdin
	command.Stdout = os.Stdout
	command.Stderr = os.Stderr
	if err := command.Run(); err != nil {
		var exit *exec.ExitError
		if errors.As(err, &exit) {
			return exit.ExitCode(), true
		}
		fmt.Fprintf(os.Stderr, "caparazon-wm: no se pudo ejecutar el puente de niri: %v\n", err)
		return 1, true
	}
	return 0, true
}

// compactJSON convierte un mapa ya decodeado a JSON compacto para reutilizar
// campos genéricos en las respuestas.
func compactJSON(value any) string {
	raw, _ := json.Marshal(value)
	return strings.TrimSpace(string(raw))
}
