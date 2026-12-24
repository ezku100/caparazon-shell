package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

func cmdHelp(_ []string) error {
	fmt.Print(helpText)
	return nil
}

func cmdVersion(_ []string) error {
	fmt.Printf("Caparazón Shell %s\n", detectVersion())
	return nil
}

func cmdPath(args []string) error {
	if len(args) > 1 {
		return fail("Uso: caparazon path [shell|config|cache|repo]", 2)
	}
	target := ""
	if len(args) == 1 {
		target = strings.ToLower(strings.TrimSpace(args[0]))
	}
	if target != "" {
		switch target {
		case "shell":
			shell := detectShell()
			if shell == "" {
				return fail("No se detecta una shell de Caparazón instalada.", 1)
			}
			fmt.Println(shell)
			return nil
		case "config":
			fmt.Println(configDir())
			return nil
		case "cache":
			fmt.Println(cacheDir())
			return nil
		case "repo":
			repo := detectRepo()
			if repo == "" {
				return fail("No se detecta el repositorio (usa CAPARAZON_REPO o ejecuta desde el repo o configura update.conf).", 1)
			}
			fmt.Println(repo)
			return nil
		default:
			return fail(fmt.Sprintf("Ruta desconocida: %s. Usa shell, config, cache o repo.", target), 2)
		}
	}
	shell := detectShell()
	repo := detectRepo()
	shellText := "(no detectado)"
	if shell != "" {
		shellText = shell
	}
	repoText := "(no detectado)"
	if repo != "" {
		repoText = repo
	}
	fmt.Printf("shell   %s\n", shellText)
	fmt.Printf("config  %s\n", configDir())
	fmt.Printf("cache   %s\n", cacheDir())
	fmt.Printf("repo    %s\n", repoText)
	return nil
}

func summarizeStyle() map[string]any {
	path := stylePath()
	if !fileExists(path) {
		return nil
	}
	data, err := readJSONObject(path, "style.json")
	if err != nil {
		return map[string]any{"path": path, "error": err.Error()}
	}
	return map[string]any{
		"path":          path,
		"style":         stringOr(data["style"], "material"),
		"auto":          boolOr(data["auto"], false),
		"profile":       stringOr(data["profile"], "caparazon"),
		"paletteSource": stringOr(data["paletteSource"], "accent"),
	}
}

func summarizeDock() map[string]any {
	path := filepath.Join(configDir(), "dock.json")
	if !fileExists(path) {
		return nil
	}
	data, err := readJSONObject(path, "dock.json")
	if err != nil {
		return map[string]any{"path": path, "error": err.Error()}
	}
	pinned := 0
	if list, ok := data["pinned"].([]any); ok {
		pinned = len(list)
	}
	scale := any(1.0)
	if value, ok := data["dockScale"]; ok {
		scale = value
	}
	return map[string]any{
		"path":        path,
		"dockPinned":  data["dockPinned"] == true,
		"dockScale":   scale,
		"dockRecolor": data["dockRecolor"],
		"pinned":      pinned,
	}
}

func summarizeWallpaper() map[string]any {
	path := wallpaperPath()
	if !fileExists(path) {
		return nil
	}
	data, err := readJSONObject(path, "wallpaper.json")
	if err != nil {
		return map[string]any{"path": path, "error": err.Error()}
	}
	folders := data["folders"]
	if folders == nil {
		folders = []any{}
	}
	scheme := stringOr(data["scheme"], "scheme-tonal-spot")
	transition := stringOr(data["transition"], "fade")
	transitionMs := data["transitionMs"]
	if transitionMs == nil {
		transitionMs = 700
	}
	return map[string]any{
		"path":                path,
		"enabled":             data["enabled"] == true,
		"current":             stringOr(data["current"], ""),
		"folders":             folders,
		"scheme":              scheme,
		"colorsFromWallpaper": data["colorsFromWallpaper"] == true,
		"transition":          transition,
		"transitionMs":        transitionMs,
		"kenBurns":            data["kenBurns"] == true,
	}
}

func stringOr(value any, fallback string) string {
	if text, ok := value.(string); ok {
		return text
	}
	return fallback
}

func boolOr(value any, fallback bool) bool {
	if flag, ok := value.(bool); ok {
		return flag
	}
	return fallback
}

func buildStatus() map[string]any {
	shell := detectShell()
	repo := detectRepo()
	state := serviceState()
	style := summarizeStyle()
	dock := summarizeDock()
	wallpaper := summarizeWallpaper()
	shellValue := any(nil)
	if shell != "" {
		shellValue = shell
	}
	repoValue := any(nil)
	if repo != "" {
		repoValue = repo
	}
	var styleValue any = style
	if style == nil {
		styleValue = nil
	}
	var dockValue any = dock
	if dock == nil {
		dockValue = nil
	}
	var wallpaperValue any = wallpaper
	if wallpaper == nil {
		wallpaperValue = nil
	}
	return map[string]any{
		"service": map[string]any{
			"name":   serviceName,
			"state":  state,
			"active": state == "active",
		},
		"service_active": state == "active",
		"service_state":  state,
		"shell":          shellValue,
		"version":        detectVersion(),
		"compositor":     detectCompositor(),
		"config_dir":     configDir(),
		"repo":           repoValue,
		"style":          styleValue,
		"dock":           dockValue,
		"wallpaper":      wallpaperValue,
	}
}

func cmdStatus(args []string) error {
	jsonOutput := false
	for _, arg := range args {
		switch arg {
		case "--json":
			jsonOutput = true
		case "-h", "--help":
			fmt.Println("Uso: caparazon status [--json]")
			return nil
		default:
			return fail(fmt.Sprintf("Opción desconocida para status: %s", arg), 2)
		}
	}
	data := buildStatus()
	if jsonOutput {
		raw, _ := json.MarshalIndent(data, "", "  ")
		fmt.Println(string(raw))
		return nil
	}
	service := data["service"].(map[string]any)
	state := service["state"]
	fmt.Printf("Servicio:   %v (%s)\n", state, serviceName)
	if data["shell"] != nil {
		fmt.Printf("Shell:      %v\n", data["shell"])
	} else {
		fmt.Println("Shell:      (no detectada)")
	}
	fmt.Printf("Versión:    %v\n", data["version"])
	fmt.Printf("Compositor: %v\n", data["compositor"])
	if style, ok := data["style"].(map[string]any); ok {
		if _, hasError := style["error"]; hasError {
			fmt.Printf("Estilo:     error (%v)\n", style["error"])
		} else {
			fmt.Printf("Estilo:     style=%v auto=%v profile=%v paletteSource=%v\n",
				style["style"], style["auto"], style["profile"], style["paletteSource"])
		}
	} else {
		fmt.Println("Estilo:     sin style.json")
	}
	if dock, ok := data["dock"].(map[string]any); ok {
		if _, hasError := dock["error"]; hasError {
			fmt.Printf("Dock:       error (%v)\n", dock["error"])
		} else {
			fmt.Printf("Dock:       anclado=%v escala=%v apps_ancladas=%v\n",
				dock["dockPinned"], dock["dockScale"], dock["pinned"])
		}
	} else {
		fmt.Println("Dock:       sin dock.json")
	}
	if wallpaper, ok := data["wallpaper"].(map[string]any); ok {
		if _, hasError := wallpaper["error"]; hasError {
			fmt.Printf("Fondo:      error (%v)\n", wallpaper["error"])
		} else {
			current := wallpaper["current"]
			if current == "" {
				current = "(ninguno)"
			}
			fmt.Printf("Fondo:      enabled=%v current=%v scheme=%v transition=%v (%v ms)\n",
				wallpaper["enabled"], current, wallpaper["scheme"], wallpaper["transition"], wallpaper["transitionMs"])
		}
	} else {
		fmt.Println("Fondo:      sin wallpaper.json")
	}
	return nil
}

type doctorCheck struct {
	Name    string `json:"name"`
	Status  string `json:"status"`
	Message string `json:"message"`
}

func cmdDoctor(args []string) error {
	jsonOutput := false
	for _, arg := range args {
		switch arg {
		case "--json":
			jsonOutput = true
		case "-h", "--help":
			fmt.Println("Uso: caparazon doctor [--json]")
			return nil
		default:
			return fail(fmt.Sprintf("Opción desconocida para doctor: %s", arg), 2)
		}
	}
	checks := []doctorCheck{}
	add := func(name, status, message string) {
		checks = append(checks, doctorCheck{Name: name, Status: status, Message: message})
	}
	binaryChecks := []struct {
		name  string
		level string
		hint  string
	}{
		{"python3", "warning", "Opcional: motor externo accent-theme (scripts de paleta). La shell y su backend Go funcionan sin Python."},
		{"quickshell", "error", "Necesario para arrancar Caparazón Shell."},
		{"matugen", "warning", "Opcional: paletas dinámicas en Plasma."},
		{"ffmpeg", "warning", "Opcional: miniaturas y paletas de fondos."},
		{"playerctl", "warning", "Opcional: teclas multimedia."},
		{"caparazon-wm", "error", "Necesario para el control del escritorio."},
		{"caparazon-shell-ipc", "warning", "Recomendado para abrir menús desde otros programas."},
	}
	for _, item := range binaryChecks {
		found := findBinary(item.name)
		if found == "" {
			add("binario:"+item.name, item.level,
				fmt.Sprintf("No se encontró %s en el PATH ni en ~/.local/bin. %s", item.name, item.hint))
		} else {
			add("binario:"+item.name, "ok", fmt.Sprintf("%s: %s", item.name, found))
		}
	}
	shell := detectShell()
	if shell == "" {
		add("shell:instalada", "error",
			fmt.Sprintf("No se encontró la shell instalada (ni unit, ni autostart ni %s).",
				filepath.Join(kdeutil.ConfigHome(), "quickshell", "caparazon")))
	} else {
		add("shell:instalada", "ok", fmt.Sprintf("Shell instalada: %s", shell))
		required := []struct {
			label string
			path  string
			kind  string
		}{
			{"shell.qml", filepath.Join(shell, "shell.qml"), "file"},
			{"modules/", filepath.Join(shell, "modules"), "dir"},
			{"theme/", filepath.Join(shell, "theme"), "dir"},
			{"components/", filepath.Join(shell, "components"), "dir"},
			{"assets/", filepath.Join(shell, "assets"), "dir"},
			{"scripts/caparazon-shell", filepath.Join(shell, "scripts", "caparazon-shell"), "exec"},
		}
		for _, item := range required {
			ok := false
			switch item.kind {
			case "dir":
				ok = dirExists(item.path)
			case "exec":
				ok = isExecutable(item.path)
			default:
				ok = fileExists(item.path)
			}
			if ok {
				add("archivo:"+item.label, "ok", fmt.Sprintf("Presente: %s", item.path))
			} else {
				suffix := " (falta)"
				if item.kind == "exec" {
					suffix = " (falta o no es ejecutable)"
				}
				add("archivo:"+item.label, "error", fmt.Sprintf("Archivo instalado %s%s: %s", item.label, suffix, item.path))
			}
		}
		if tool := wallpaperTool(); tool != "" {
			add("herramienta:caparazon-wallpaper", "ok",
				fmt.Sprintf("caparazon-wallpaper: %s", tool))
		} else {
			add("herramienta:caparazon-wallpaper", "warning",
				"Falta caparazon-wallpaper en el PATH; reinstala con ./install.sh si lo necesitas.")
		}
	}
	unit := filepath.Join(kdeutil.ConfigHome(), "systemd", "user", serviceName)
	if !systemctlEnabled() || systemctlBin() == "" {
		add("servicio:systemd", "warning", "systemd no disponible o desactivado; no se pudo comprobar el servicio.")
	} else if !fileExists(unit) {
		add("servicio:systemd", "warning",
			fmt.Sprintf("No existe la unidad %s; la shell aún no está instalada como servicio.", unit))
	} else {
		state := serviceState()
		if state == "active" {
			add("servicio:systemd", "ok", fmt.Sprintf("%s está activo.", serviceName))
		} else {
			add("servicio:systemd", "warning", fmt.Sprintf("%s no está activo (estado: %s).", serviceName, state))
		}
	}
	wm := kdeutil.FindAny("caparazon-wm")
	if wm == "" {
		add("tema:iconos", "warning", "No se pudo comprobar el tema de iconos: falta caparazon-wm.")
	} else {
		res := kdeutil.RunTimeout(5e9, wm, "icon-theme")
		if res.Code == 0 {
			detail := "Tema de iconos consultado"
			var payload map[string]any
			if json.Unmarshal([]byte(res.Stdout), &payload) == nil {
				if current, ok := payload["current"].(string); ok && current != "" {
					detail = "Tema de iconos actual: " + current
				}
			} else if raw := strings.TrimSpace(res.Stdout); raw != "" {
				detail = "Tema de iconos: " + strings.Split(raw, "\n")[0]
			}
			add("tema:iconos", "ok", detail)
		} else {
			detail := strings.TrimSpace(res.Stderr)
			if detail == "" {
				detail = fmt.Sprintf("código %d", res.Code)
			}
			add("tema:iconos", "warning", "No se pudo consultar el tema de iconos: "+detail)
		}
	}
	errorsList := []string{}
	warnings := []string{}
	for _, check := range checks {
		if check.Status == "error" {
			errorsList = append(errorsList, check.Message)
		} else if check.Status == "warning" {
			warnings = append(warnings, check.Message)
		}
	}
	payload := map[string]any{
		"ok":       len(errorsList) == 0,
		"errors":   errorsList,
		"warnings": warnings,
		"checks":   checks,
	}
	if jsonOutput {
		raw, _ := json.MarshalIndent(payload, "", "  ")
		fmt.Println(string(raw))
	} else {
		fmt.Println("Doctor de Caparazón Shell")
		labels := map[string]string{"ok": "OK", "warning": "AVISO", "error": "ERROR"}
		for _, check := range checks {
			label := labels[check.Status]
			if label == "" {
				label = strings.ToUpper(check.Status)
			}
			fmt.Printf("[%s] %s\n", label, check.Message)
		}
		okCount := 0
		for _, check := range checks {
			if check.Status == "ok" {
				okCount++
			}
		}
		fmt.Printf("Resumen: %d correctos, %d avisos, %d errores.\n", okCount, len(warnings), len(errorsList))
	}
	if len(errorsList) > 0 {
		return &cliError{code: 1}
	}
	return nil
}

func cmdServiceState(args []string) error {
	_ = os.Stdout
	return nil
}
