package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"caparazon/backend/internal/kdeutil"
)

func runInheritExit(command []string, description string) error {
	code, err := runInherit(command, description)
	if err != nil {
		return err
	}
	if code != 0 {
		return &cliError{code: code}
	}
	return nil
}

func runWMCapture(args ...string) (kdeutil.Result, error) {
	command := findWMCommand()
	if len(command) == 0 {
		return kdeutil.Result{}, fail("No se encontró caparazon-wm en el PATH ni en ~/.local/bin.", 1)
	}
	full := append([]string{}, command[1:]...)
	full = append(full, args...)
	return kdeutil.RunTimeout(30*time.Second, command[0], full...), nil
}

func cmdLock(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon lock")
			return nil
		}
		return fail(fmt.Sprintf("Opción desconocida para lock: %s", arg), 2)
	}
	if loginctl := findBinary("loginctl"); loginctl != "" {
		return runInheritExit([]string{loginctl, "lock-session"}, "loginctl")
	}
	if qdbus6 := findBinary("qdbus6"); qdbus6 != "" {
		return runInheritExit([]string{qdbus6, "org.kde.screensaver", "/ScreenSaver", "org.freedesktop.ScreenSaver.Lock"}, "qdbus6")
	}
	if qdbus := findBinary("qdbus"); qdbus != "" {
		return runInheritExit([]string{qdbus, "org.kde.screensaver", "/ScreenSaver", "org.freedesktop.KScreenSaver.Lock"}, "qdbus")
	}
	if dbusSend := findBinary("dbus-send"); dbusSend != "" {
		return runInheritExit([]string{dbusSend, "--session", "--print-reply", "--dest=org.kde.screensaver", "/ScreenSaver", "org.freedesktop.ScreenSaver.Lock"}, "dbus-send")
	}
	return fail("No se pudo bloquear la sesión: faltan loginctl, qdbus6 y dbus-send.", 1)
}

func cmdSuspend(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon suspend")
			return nil
		}
		return fail(fmt.Sprintf("Opción desconocida para suspend: %s", arg), 2)
	}
	if systemctl := systemctlBin(); systemctl != "" {
		return runInheritExit([]string{systemctl, "suspend"}, "systemctl")
	}
	if loginctl := findBinary("loginctl"); loginctl != "" {
		return runInheritExit([]string{loginctl, "suspend"}, "loginctl")
	}
	if dbusSend := findBinary("dbus-send"); dbusSend != "" {
		return runInheritExit([]string{dbusSend, "--system", "--print-reply", "--dest=org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager.Suspend", "boolean:true"}, "dbus-send")
	}
	return fail("No se pudo suspender: systemctl, loginctl y dbus-send no están disponibles.", 1)
}

func cmdScreen(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon screen [on|off]")
			return nil
		}
	}
	if len(args) != 1 {
		return fail("Uso: caparazon screen [on|off]", 2)
	}
	state := strings.ToLower(strings.TrimSpace(args[0]))
	switch state {
	case "on", "encender", "encendida":
		state = "on"
	case "off", "apagar", "apagada":
		state = "off"
	default:
		return fail(fmt.Sprintf("Estado inválido para screen: %q. Usa on u off.", args[0]), 2)
	}
	if detectCompositor() == "niri" || (detectCompositor() == "desconocido" && strings.TrimSpace(os.Getenv("NIRI_SOCKET")) != "") {
		niri := findBinary("niri")
		if niri == "" {
			return fail("No se encontró niri en el PATH para controlar la pantalla.", 1)
		}
		action := "power-off-monitors"
		if state == "on" {
			action = "power-on-monitors"
		}
		if err := runInheritExit([]string{niri, "msg", "action", action}, "niri"); err != nil {
			return err
		}
		fmt.Printf("Pantalla: %s.\n", state)
		return nil
	}
	kscreen := findBinary("kscreen-doctor")
	if kscreen == "" {
		return fail("No se encontró kscreen-doctor en el PATH para controlar la pantalla.", 1)
	}
	if err := runInheritExit([]string{kscreen, "--dpms", state}, "kscreen-doctor"); err != nil {
		return err
	}
	fmt.Printf("Pantalla: %s.\n", state)
	return nil
}

type brightnessInfo struct {
	Available bool
	Percent   int
	Display   string
	Backend   string
	Error     string
}

func parseBrightnessResult(res kdeutil.Result) (brightnessInfo, error) {
	if res.Code != 0 {
		message := strings.TrimSpace(res.Stderr)
		if message == "" {
			message = strings.TrimSpace(res.Stdout)
		}
		if message == "" {
			message = fmt.Sprintf("caparazon-wm brightness terminó con código %d", res.Code)
		}
		code := res.Code
		if code <= 0 {
			code = 1
		}
		return brightnessInfo{}, fail(message, code)
	}
	var payload map[string]any
	if err := json.Unmarshal([]byte(res.Stdout), &payload); err != nil {
		return brightnessInfo{}, fail(fmt.Sprintf("caparazon-wm brightness devolvió una respuesta inválida: %v", err), 1)
	}
	info := brightnessInfo{
		Available: payload["available"] == true,
		Display:   stringOr(payload["display"], ""),
		Backend:   stringOr(payload["backend"], ""),
		Error:     stringOr(payload["error"], ""),
	}
	if value, ok := payload["percent"].(float64); ok {
		info.Percent = int(value)
	}
	if !info.Available {
		message := info.Error
		if message == "" {
			message = "brillo no disponible"
		}
		return brightnessInfo{}, fail(message, 1)
	}
	return info, nil
}

func brightnessRead() (brightnessInfo, error) {
	res, err := runWMCapture("brightness")
	if err != nil {
		return brightnessInfo{}, err
	}
	return parseBrightnessResult(res)
}

func brightnessSet(percent int) (brightnessInfo, error) {
	if percent < 0 {
		percent = 0
	}
	if percent > 100 {
		percent = 100
	}
	res, err := runWMCapture("brightness", "--set", strconv.Itoa(percent))
	if err != nil {
		return brightnessInfo{}, err
	}
	info, err := parseBrightnessResult(res)
	if err != nil {
		return brightnessInfo{}, err
	}
	if info.Percent == 0 && percent != 0 {
		info.Percent = percent
	}
	return info, nil
}

func brightnessSavedPath() string {
	return filepath.Join(configDir(), "brightness.json")
}

func cmdBrightness(args []string) error {
	if len(args) == 1 && (args[0] == "-h" || args[0] == "--help") {
		fmt.Println("Uso: caparazon brightness [0-100 | +/-delta | -s | -r | -l]")
		return nil
	}
	if len(args) > 1 {
		return fail("Uso: caparazon brightness [0-100 | +/-delta | -s | -r | -l]", 2)
	}
	if len(args) == 0 || args[0] == "-l" || args[0] == "--list" || args[0] == "status" {
		info, err := brightnessRead()
		if err != nil {
			return err
		}
		detail := info.Display
		if detail == "" {
			detail = "(pantalla)"
		}
		if info.Backend != "" {
			detail += ", " + info.Backend
		}
		fmt.Printf("Brillo: %d%% (%s)\n", info.Percent, detail)
		return nil
	}
	arg := strings.TrimSpace(args[0])
	switch arg {
	case "-s", "--save":
		info, err := brightnessRead()
		if err != nil {
			return err
		}
		if err := writeJSONFile(brightnessSavedPath(), map[string]any{"percent": info.Percent}); err != nil {
			return err
		}
		fmt.Printf("Brillo guardado: %d%%\n", info.Percent)
		return nil
	case "-r", "--restore":
		data, err := readJSONObject(brightnessSavedPath(), "brightness.json")
		if err != nil {
			return err
		}
		percent := 0
		switch value := data["percent"].(type) {
		case float64:
			percent = int(value)
		case string:
			percent, _ = strconv.Atoi(strings.TrimSpace(value))
		}
		info, err := brightnessSet(percent)
		if err != nil {
			return err
		}
		fmt.Printf("Brillo restaurado: %d%%\n", info.Percent)
		return nil
	}
	if strings.HasPrefix(arg, "+") || strings.HasPrefix(arg, "-") {
		raw := arg[1:]
		delta, err := strconv.Atoi(raw)
		if err != nil || raw == "" {
			return fail(fmt.Sprintf("Valor de brillo inválido: %q", arg), 2)
		}
		if strings.HasPrefix(arg, "-") {
			delta = -delta
		}
		info, err := brightnessRead()
		if err != nil {
			return err
		}
		next, err := brightnessSet(info.Percent + delta)
		if err != nil {
			return err
		}
		fmt.Printf("Brillo: %d%%\n", next.Percent)
		return nil
	}
	percent, err := strconv.Atoi(arg)
	if err != nil || percent < 0 || percent > 100 {
		return fail(fmt.Sprintf("Valor de brillo inválido: %q. Usa 0-100, +/-delta, -s, -r o -l.", arg), 2)
	}
	info, err := brightnessSet(percent)
	if err != nil {
		return err
	}
	fmt.Printf("Brillo: %d%%\n", info.Percent)
	return nil
}

func cmdScreenshot(args []string) error {
	if len(args) == 1 && (args[0] == "-h" || args[0] == "--help") {
		fmt.Println("Uso: caparazon screenshot [full|window|region]")
		return nil
	}
	if len(args) > 1 {
		return fail("Uso: caparazon screenshot [full|window|region]", 2)
	}
	mode := "full"
	if len(args) == 1 {
		mode = strings.ToLower(strings.TrimSpace(args[0]))
	}
	if mode != "full" && mode != "window" && mode != "region" {
		return fail(fmt.Sprintf("Modo inválido para screenshot: %q. Usa full, window o region.", mode), 2)
	}
	command := findWMCommand()
	if len(command) == 0 {
		return fail("No se encontró caparazon-wm en el PATH ni en ~/.local/bin.", 1)
	}
	return runInheritExit(append(command, "screenshot", mode), "caparazon-wm")
}

func cmdRecord(args []string) error {
	if len(args) == 0 || (len(args) == 1 && (args[0] == "-h" || args[0] == "--help")) {
		fmt.Println("Uso: caparazon record start|stop|pause|resume|status|settings|set <clave> <valor>")
		return nil
	}
	command := findWMCommand()
	if len(command) == 0 {
		return fail("No se encontró caparazon-wm en el PATH ni en ~/.local/bin.", 1)
	}
	return runInheritExit(append(command, append([]string{"record"}, args...)...), "caparazon-wm")
}

func cmdNightlight(args []string) error {
	if len(args) == 1 && (args[0] == "-h" || args[0] == "--help") {
		fmt.Println("Uso: caparazon nightlight [--level soft|medium|strong | --off | status]")
		return nil
	}
	command := findWMCommand()
	if len(command) == 0 {
		return fail("No se encontró caparazon-wm en el PATH ni en ~/.local/bin.", 1)
	}
	rest := []string{}
	handled := false
	if len(args) == 0 {
		handled = true
	} else if len(args) == 1 {
		switch args[0] {
		case "off":
			rest = []string{"--off"}
			handled = true
		case "soft", "medium", "strong":
			rest = []string{"--level", args[0]}
			handled = true
		case "on":
			rest = []string{"--level", "medium"}
			handled = true
		case "status", "show":
			rest = []string{}
			handled = true
		}
	}
	if !handled {
		rest = args
	}
	return runInheritExit(append(command, append([]string{"nightlight"}, rest...)...), "caparazon-wm")
}

func cmdPowerProfile(args []string) error {
	if len(args) == 1 && (args[0] == "-h" || args[0] == "--help") {
		fmt.Println("Uso: caparazon power-profile [status | --set <perfil> | <perfil>]")
		return nil
	}
	command := findWMCommand()
	if len(command) == 0 {
		return fail("No se encontró caparazon-wm en el PATH ni en ~/.local/bin.", 1)
	}
	rest := []string{}
	if len(args) == 1 {
		if args[0] == "status" || args[0] == "show" {
			rest = []string{}
		} else {
			rest = []string{"--set", args[0]}
		}
	} else if len(args) > 0 {
		rest = args
	}
	return runInheritExit(append(command, append([]string{"power-profile"}, rest...)...), "caparazon-wm")
}

func cmdColorPicker(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon colorpicker")
			return nil
		}
		return fail(fmt.Sprintf("Opción desconocida para colorpicker: %s", arg), 2)
	}
	picker := findBinary("kcolorchooser")
	if picker == "" {
		return fail("No se encontró kcolorchooser. Instálalo para usar el selector de color.", 1)
	}
	return runInheritExit([]string{picker, "--print"}, "kcolorchooser")
}

func cmdRun(args []string) error {
	if len(args) == 0 {
		return fail("Uso: caparazon run <menu|panel|power|configs|lock|screenshot|record>", 2)
	}
	if args[0] == "-h" || args[0] == "--help" {
		fmt.Println("Uso: caparazon run <menu|panel [categoría]|power|configs|lock|screenshot [modo]|record ...>")
		return nil
	}
	command := strings.ToLower(strings.TrimSpace(args[0]))
	rest := args[1:]
	switch command {
	case "menu", "apps", "launcher":
		return cmdMenu(append([]string{"open"}, rest...))
	case "panel", "secondmenu":
		return cmdPanel(append([]string{"open"}, rest...))
	case "power", "session":
		return cmdPower(append([]string{"open"}, rest...))
	case "configs", "config", "settings":
		return cmdPanel([]string{"configs"})
	case "calendar", "calendario":
		return cmdPanel([]string{"calendario"})
	case "music", "musica":
		return cmdPanel([]string{"musica"})
	case "quick", "rapidas":
		return cmdPanel([]string{"rapidas"})
	case "wallpaper", "fondos":
		return cmdPanel([]string{"fondos"})
	case "lock":
		return cmdLock(rest)
	case "screenshot":
		return cmdScreenshot(rest)
	case "record":
		return cmdRecord(rest)
	default:
		return fail(fmt.Sprintf("Comando inválido para run: %q", args[0]), 2)
	}
}

func cmdToggle(args []string) error {
	if len(args) == 0 {
		return fail("Uso: caparazon toggle <menu|panel|power>", 2)
	}
	if args[0] == "-h" || args[0] == "--help" {
		fmt.Println("Uso: caparazon toggle <menu|panel|power>")
		return nil
	}
	if len(args) > 1 {
		return fail("Uso: caparazon toggle <menu|panel|power>", 2)
	}
	switch strings.ToLower(strings.TrimSpace(args[0])) {
	case "menu", "apps", "launcher":
		return cmdMenu([]string{"toggle"})
	case "panel", "secondmenu":
		return cmdPanel([]string{"toggle"})
	case "power", "session":
		return cmdPower([]string{"toggle"})
	default:
		return fail(fmt.Sprintf("Función inválida para toggle: %q. Usa menu, panel o power.", args[0]), 2)
	}
}
