package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"caparazon/backend/internal/kdeutil"
)

var wallpaperExtensions = map[string]bool{
	".jpg": true, ".jpeg": true, ".png": true, ".webp": true, ".bmp": true,
	".tif": true, ".tiff": true, ".svg": true, ".avif": true, ".gif": true,
	".mp4": true, ".webm": true, ".mov": true, ".avi": true, ".mkv": true, ".m4v": true,
}

var validSchemes = []string{
	"scheme-tonal-spot", "scheme-vibrant", "scheme-expressive", "scheme-content",
	"scheme-fidelity", "scheme-neutral", "scheme-monochrome", "scheme-rainbow",
	"scheme-fruit-salad",
}
var validTransitions = []string{"fade", "zoom", "slide"}

const (
	defaultScheme       = "scheme-tonal-spot"
	defaultTransition   = "fade"
	defaultTransitionMs = 700
	minTransitionMs     = 200
	maxTransitionMs     = 1500
)

func wallpaperTool() string {
	if found := kdeutil.FindAny("caparazon-wallpaper"); found != "" {
		return found
	}
	for _, base := range []string{detectRepo(), repoRootFromScript()} {
		if base == "" {
			continue
		}
		for _, candidate := range []string{
			filepath.Join(base, "backend", "bin", "caparazon-wallpaper"),
			filepath.Join(base, "integration", "bin", "caparazon-wallpaper"),
		} {
			if info, err := os.Stat(candidate); err == nil && !info.IsDir() && info.Mode()&0o111 != 0 {
				return candidate
			}
		}
	}
	return ""
}

func runWallpaperScript(args []string, timeout time.Duration) (int, string, string, error) {
	tool := wallpaperTool()
	if tool == "" {
		return 1, "", "", fail("No se encontró caparazon-wallpaper en el PATH ni en ~/.local/bin.", 1)
	}
	res := kdeutil.RunTimeout(timeout, tool, args...)
	if res.Err != nil && res.Code == 127 {
		return 1, "", "", fail("No se pudo ejecutar caparazon-wallpaper: "+res.Err.Error(), 1)
	}
	return res.Code, res.Stdout, res.Stderr, nil
}

func translateJSONError(prefix, stdout, stderr string, code int) error {
	message := ""
	for _, stream := range []string{stderr, stdout} {
		text := strings.TrimSpace(stream)
		if text == "" {
			continue
		}
		var payload map[string]any
		if json.Unmarshal([]byte(text), &payload) == nil {
			if errText, ok := payload["error"].(string); ok {
				message = errText
				break
			}
		}
		message = text
		break
	}
	if message == "" {
		message = fmt.Sprintf("%s falló con código %d.", prefix, code)
	}
	if code <= 0 {
		code = 1
	}
	return fail(message, code)
}

func executeWallpaperJSON(args []string) (any, error) {
	code, stdout, stderr, err := runWallpaperScript(args, 40*time.Second)
	if err != nil {
		return nil, err
	}
	if code != 0 {
		return nil, translateJSONError("caparazon-wallpaper", stdout, stderr, code)
	}
	var payload any
	if err := json.Unmarshal([]byte(stdout), &payload); err != nil {
		return nil, fail(fmt.Sprintf("caparazon-wallpaper devolvió una respuesta JSON no válida: %v", err), 1)
	}
	return payload, nil
}

func loadWallpaperConfig() map[string]any {
	path := wallpaperPath()
	if !fileExists(path) {
		return nil
	}
	data, err := readJSONObject(path, "wallpaper.json")
	if err != nil {
		return nil
	}
	return data
}

func wallpaperStatusText(data map[string]any, path string) string {
	foldersText := "sin carpetas configuradas"
	if folders, ok := data["folders"].([]any); ok && len(folders) > 0 {
		items := make([]string, 0, len(folders))
		for _, item := range folders {
			items = append(items, fmt.Sprint(item))
		}
		foldersText = strings.Join(items, ", ")
	}
	current := stringOr(data["current"], "")
	if current == "" {
		current = "(ninguno)"
	}
	lines := []string{
		fmt.Sprintf("Configuración de fondos (%s)", path),
		fmt.Sprintf("  enabled:              %v", data["enabled"] == true),
		fmt.Sprintf("  current:              %s", current),
		fmt.Sprintf("  folders:              %s", foldersText),
		fmt.Sprintf("  scheme:               %v", valueOrDefault(data, "scheme", defaultScheme)),
		fmt.Sprintf("  colorsFromWallpaper:  %v", data["colorsFromWallpaper"] == true),
		fmt.Sprintf("  transition:           %v", valueOrDefault(data, "transition", defaultTransition)),
		fmt.Sprintf("  transitionMs:         %v", valueOrDefault(data, "transitionMs", defaultTransitionMs)),
		fmt.Sprintf("  kenBurns:             %v", data["kenBurns"] == true),
	}
	return strings.Join(lines, "\n")
}

func validateWallpaperFile(raw string) (string, error) {
	path := expandAbsolute(raw)
	info, err := os.Stat(path)
	if err != nil {
		return "", fail(fmt.Sprintf("El archivo de fondo no existe: %s", path), 1)
	}
	if info.IsDir() {
		return "", fail(fmt.Sprintf("La ruta no es un archivo: %s", path), 1)
	}
	suffix := strings.ToLower(filepath.Ext(path))
	if !wallpaperExtensions[suffix] {
		if suffix == "" {
			suffix = "(sin extensión)"
		}
		supported := []string{}
		for ext := range wallpaperExtensions {
			supported = append(supported, ext)
		}
		return "", fail(fmt.Sprintf("Extensión no soportada para fondo: %s", suffix), 2)
	}
	return filepath.Clean(path), nil
}

func extractWallpaperPalette(source, scheme string, quiet bool) bool {
	tool := wallpaperTool()
	args := []string{"extract", source, "--cache", cacheDir(), "--scheme", scheme}
	if tool == "" {
		if !quiet {
			fmt.Fprintln(os.Stderr, "Aviso: no se encontró caparazon-wallpaper; no se precalentaron las paletas del fondo.")
		}
		return false
	}
	res := kdeutil.RunTimeout(20*time.Second, tool, args...)
	if res.Code != 0 || res.Err != nil {
		if !quiet {
			message := strings.TrimSpace(res.Stderr)
			if message == "" && res.Code != 0 {
				message = fmt.Sprintf("código %d", res.Code)
			}
			if message == "" {
				message = fmt.Sprint(res.Err)
			}
			fmt.Fprintf(os.Stderr, "Aviso: no se pudo precalentar la paleta del fondo: %s\n", message)
		}
		return false
	}
	return true
}

func cmdWallpaper(args []string) error {
	if len(args) == 0 || args[0] == "status" || args[0] == "estado" {
		rest := []string{}
		if len(args) > 0 {
			rest = args[1:]
		}
		jsonOutput := false
		for _, arg := range rest {
			switch arg {
			case "--json":
				jsonOutput = true
			case "-h", "--help":
				fmt.Println("Uso: caparazon wallpaper [status] [--json]")
				return nil
			default:
				return fail(fmt.Sprintf("Opción desconocida para wallpaper status: %s", arg), 2)
			}
		}
		path := wallpaperPath()
		data := loadWallpaperConfig()
		if data == nil {
			if jsonOutput {
				fmt.Println("null")
				return nil
			}
			fmt.Printf("Aviso: no existe %s. Todavía no se ha configurado un fondo.\n", path)
			return nil
		}
		if jsonOutput {
			writeStdoutJSONIndent(data)
			return nil
		}
		fmt.Println(wallpaperStatusText(data, path))
		return nil
	}
	if args[0] == "-h" || args[0] == "--help" {
		fmt.Println("Uso: caparazon wallpaper [status|list|set|extract] ...\n  wallpaper list [--json]\n  wallpaper set <archivo> [opciones]\n  wallpaper extract <archivo> [--scheme <esquema>]")
		return nil
	}
	switch strings.ToLower(args[0]) {
	case "list":
		return cmdWallpaperList(args[1:])
	case "set":
		return cmdWallpaperSet(args[1:])
	case "extract":
		return cmdWallpaperExtract(args[1:])
	default:
		if strings.HasPrefix(args[0], "-") {
			return fail(fmt.Sprintf("Subcomando desconocido para wallpaper: %q. Usa status, list, set o extract.", args[0]), 2)
		}
		return cmdWallpaperSet(args)
	}
}

func cmdWallpaperList(args []string) error {
	jsonOutput := false
	for _, arg := range args {
		switch arg {
		case "--json":
			jsonOutput = true
		case "-h", "--help":
			fmt.Println("Uso: caparazon wallpaper list [--json]")
			return nil
		default:
			return fail(fmt.Sprintf("Opción desconocida para wallpaper list: %s", arg), 2)
		}
	}
	existing := loadWallpaperConfig()
	folders := []string{}
	if existing != nil {
		if raw, ok := existing["folders"].([]any); ok {
			for _, item := range raw {
				if text, ok := item.(string); ok && strings.TrimSpace(text) != "" {
					folders = append(folders, kdeutil.ExpandHome(strings.TrimSpace(text)))
				}
			}
		}
	}
	var payload map[string]any
	if len(folders) == 0 {
		payload = map[string]any{"ok": true, "wallpapers": []any{}, "folders": []any{}}
	} else {
		scanArgs := []string{"scan", "--cache", cacheDir()}
		for _, folder := range folders {
			scanArgs = append(scanArgs, "--dir", folder)
		}
		raw, err := executeWallpaperJSON(scanArgs)
		if err != nil {
			return err
		}
		var ok bool
		payload, ok = raw.(map[string]any)
		if !ok {
			return fail("wallpaper.py scan devolvió una respuesta inesperada.", 1)
		}
	}
	wallpapers, _ := payload["wallpapers"].([]any)
	if wallpapers == nil {
		wallpapers = []any{}
		payload["wallpapers"] = wallpapers
	}
	if jsonOutput {
		writeStdoutJSONIndent(payload)
		return nil
	}
	if len(wallpapers) == 0 {
		if scanned, ok := payload["folders"].([]any); ok && len(scanned) > 0 {
			items := make([]string, 0, len(scanned))
			for _, f := range scanned {
				items = append(items, fmt.Sprint(f))
			}
			fmt.Println("No se encontraron fondos en: " + strings.Join(items, ", "))
		} else {
			fmt.Println("No se encontraron fondos en las carpetas configuradas.")
		}
		return nil
	}
	type row struct{ name, path string }
	rows := []row{}
	maxName, maxPath := len("NOMBRE"), len("RUTA")
	for _, item := range wallpapers {
		entry, ok := item.(map[string]any)
		if !ok {
			continue
		}
		name := stringOr(entry["name"], "")
		path := stringOr(entry["path"], "")
		rows = append(rows, row{name, path})
		if len([]rune(name)) > maxName {
			maxName = len([]rune(name))
		}
		if len([]rune(path)) > maxPath {
			maxPath = len([]rune(path))
		}
	}
	fmt.Printf("%-*s  %s\n", maxName, "NOMBRE", "RUTA")
	fmt.Printf("%s  %s\n", strings.Repeat("-", maxName), strings.Repeat("-", maxPath))
	for _, item := range rows {
		fmt.Printf("%-*s  %s\n", maxName, item.name, item.path)
	}
	return nil
}

func cmdWallpaperSet(args []string) error {
	noColors := false
	noEnable := false
	noRestart := false
	scheme := ""
	transition := ""
	transitionMsRaw := ""
	kenBurnsRaw := ""
	positional := []string{}
	valueOptions := map[string]*string{
		"--scheme":        &scheme,
		"--transition":    &transition,
		"--transition-ms": &transitionMsRaw,
		"--ken-burns":     &kenBurnsRaw,
	}
	index := 0
	for index < len(args) {
		arg := args[index]
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon wallpaper <archivo> [--scheme <esquema>] [--transition fade|zoom|slide] [--transition-ms N] [--ken-burns on|off] [--no-colors] [--no-enable] [--no-restart]")
			return nil
		}
		// Acepta también las opciones cortas de siempre (-scheme, -transition...).
		if !strings.HasPrefix(arg, "--") {
			switch arg {
			case "-scheme":
				arg = "--scheme"
			case "-transition":
				arg = "--transition"
			case "-transition-ms":
				arg = "--transition-ms"
			case "-ken-burns":
				arg = "--ken-burns"
			case "-no-colors":
				arg = "--no-colors"
			case "-no-enable":
				arg = "--no-enable"
			case "-no-restart":
				arg = "--no-restart"
			default:
				if strings.HasPrefix(arg, "-scheme=") {
					arg = "--scheme=" + strings.TrimPrefix(arg, "-scheme=")
				} else if strings.HasPrefix(arg, "-transition=") {
					arg = "--transition=" + strings.TrimPrefix(arg, "-transition=")
				} else if strings.HasPrefix(arg, "-transition-ms=") {
					arg = "--transition-ms=" + strings.TrimPrefix(arg, "-transition-ms=")
				} else if strings.HasPrefix(arg, "-ken-burns=") {
					arg = "--ken-burns=" + strings.TrimPrefix(arg, "-ken-burns=")
				}
			}
		}
		if arg == "--no-colors" {
			noColors = true
			index++
			continue
		}
		if arg == "--no-enable" {
			noEnable = true
			index++
			continue
		}
		if arg == "--no-restart" {
			noRestart = true
			index++
			continue
		}
		if strings.HasPrefix(arg, "--") && strings.Contains(arg, "=") {
			key, value, _ := strings.Cut(arg, "=")
			target, ok := valueOptions[key]
			if !ok {
				return fail(fmt.Sprintf("Opción desconocida para wallpaper set: %s", key), 2)
			}
			*target = value
			index++
			continue
		}
		if target, ok := valueOptions[arg]; ok {
			if index+1 >= len(args) {
				return fail(fmt.Sprintf("Falta el valor para %s.", arg), 2)
			}
			*target = args[index+1]
			index += 2
			continue
		}
		if strings.HasPrefix(arg, "-") {
			return fail(fmt.Sprintf("Opción desconocida para wallpaper set: %s", arg), 2)
		}
		positional = append(positional, arg)
		index++
	}
	if len(positional) != 1 {
		return fail("Uso: caparazon wallpaper set <archivo> [opciones] (falta o sobra archivo).", 2)
	}
	source, err := validateWallpaperFile(positional[0])
	if err != nil {
		return err
	}
	schemeValue := ""
	if scheme != "" {
		schemeValue = strings.TrimSpace(scheme)
		if !containsString(validSchemes, schemeValue) {
			return fail(fmt.Sprintf("Esquema inválido: %q. Válidos: %s", scheme, strings.Join(validSchemes, ", ")), 2)
		}
	}
	transitionValue := ""
	if transition != "" {
		transitionValue = strings.ToLower(strings.TrimSpace(transition))
		if !containsString(validTransitions, transitionValue) {
			return fail(fmt.Sprintf("Transición inválida: %q. Usa %s.", transition, strings.Join(validTransitions, ", ")), 2)
		}
	}
	transitionMs := 0
	if transitionMsRaw != "" {
		raw := strings.TrimSpace(transitionMsRaw)
		value, ok := parseInt(raw)
		if !ok {
			return fail(fmt.Sprintf("Duración de transición inválida: %q (usa un entero entre %d y %d).", raw, minTransitionMs, maxTransitionMs), 2)
		}
		if value < minTransitionMs || value > maxTransitionMs {
			return fail(fmt.Sprintf("La duración de transición debe estar entre %d y %d ms.", minTransitionMs, maxTransitionMs), 2)
		}
		transitionMs = value
	}
	var kenBurns *bool
	if kenBurnsRaw != "" {
		flag, err := parseBoolFlag(kenBurnsRaw, "--ken-burns")
		if err != nil {
			return err
		}
		kenBurns = &flag
	}
	existing := loadWallpaperConfig()
	var data map[string]any
	if existing == nil {
		data = map[string]any{
			"enabled":             false,
			"current":             "",
			"folders":             []any{},
			"scheme":              defaultScheme,
			"colorsFromWallpaper": true,
			"transition":          defaultTransition,
			"transitionMs":        defaultTransitionMs,
			"kenBurns":            false,
		}
	} else {
		data = map[string]any{}
		for key, value := range existing {
			data[key] = value
		}
		if _, ok := data["folders"].([]any); !ok {
			data["folders"] = []any{}
		}
	}
	existingScheme := stringOr(data["scheme"], defaultScheme)
	if !containsString(validSchemes, existingScheme) {
		existingScheme = defaultScheme
	}
	existingTransition := stringOr(data["transition"], defaultTransition)
	if !containsString(validTransitions, existingTransition) {
		existingTransition = defaultTransition
	}
	existingMs := defaultTransitionMs
	if value, ok := data["transitionMs"].(float64); ok {
		ms := int(value)
		if ms >= minTransitionMs && ms <= maxTransitionMs {
			existingMs = ms
		}
	}
	data["enabled"] = !noEnable
	data["current"] = source
	if schemeValue != "" {
		data["scheme"] = schemeValue
	} else {
		data["scheme"] = existingScheme
	}
	data["colorsFromWallpaper"] = !noColors
	if transitionValue != "" {
		data["transition"] = transitionValue
	} else {
		data["transition"] = existingTransition
	}
	if transitionMs > 0 {
		data["transitionMs"] = transitionMs
	} else {
		data["transitionMs"] = existingMs
	}
	if kenBurns != nil {
		data["kenBurns"] = *kenBurns
	} else if _, ok := data["kenBurns"].(bool); !ok {
		data["kenBurns"] = false
	}
	path := wallpaperPath()
	if err := writeJSONFile(path, data); err != nil {
		return err
	}
	fmt.Printf("Fondo actualizado: %s\n", source)
	fmt.Printf("  scheme=%v transition=%v transitionMs=%v colorsFromWallpaper=%v enabled=%v\n",
		data["scheme"], data["transition"], data["transitionMs"], data["colorsFromWallpaper"], data["enabled"])
	fmt.Printf("Guardado en %s\n", path)
	if data["colorsFromWallpaper"] == true {
		if extractWallpaperPalette(source, fmt.Sprint(data["scheme"]), false) {
			fmt.Println("Paletas del fondo extraídas en la caché.")
		}
	}
	fmt.Println("La shell recarga wallpaper.json automáticamente.")
	noteShellRestart(noRestart, true)
	return nil
}

func parseInt(raw string) (int, bool) {
	value := 0
	if raw == "" {
		return 0, false
	}
	negative := false
	start := 0
	if raw[0] == '-' {
		negative = true
		start = 1
	}
	if start == len(raw) {
		return 0, false
	}
	for i := start; i < len(raw); i++ {
		if raw[i] < '0' || raw[i] > '9' {
			return 0, false
		}
		value = value*10 + int(raw[i]-'0')
	}
	if negative {
		value = -value
	}
	return value, true
}

func cmdWallpaperExtract(args []string) error {
	scheme := defaultScheme
	positional := []string{}
	index := 0
	for index < len(args) {
		arg := args[index]
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon wallpaper extract <archivo> [--scheme <esquema>]")
			return nil
		}
		if arg == "--scheme" {
			if index+1 >= len(args) {
				return fail("Falta el valor para --scheme.", 2)
			}
			scheme = args[index+1]
			index += 2
			continue
		}
		if strings.HasPrefix(arg, "--scheme=") {
			scheme = strings.TrimPrefix(arg, "--scheme=")
			index++
			continue
		}
		if strings.HasPrefix(arg, "-") {
			return fail(fmt.Sprintf("Opción desconocida para wallpaper extract: %s", arg), 2)
		}
		positional = append(positional, arg)
		index++
	}
	if len(positional) != 1 {
		return fail("Uso: caparazon wallpaper extract <archivo> [--scheme <esquema>]", 2)
	}
	scheme = strings.TrimSpace(scheme)
	if !containsString(validSchemes, scheme) {
		return fail(fmt.Sprintf("Esquema inválido: %q. Válidos: %s", scheme, strings.Join(validSchemes, ", ")), 2)
	}
	source, err := validateWallpaperFile(positional[0])
	if err != nil {
		return err
	}
	payload, err := executeWallpaperJSON([]string{"extract", source, "--cache", cacheDir(), "--scheme", scheme})
	if err != nil {
		return err
	}
	if doc, ok := payload.(map[string]any); ok {
		count := 0
		if files, ok := doc["files"].([]any); ok {
			count = len(files)
		}
		fmt.Printf("Paleta extraída para %s (esquema %s, %d archivos).\n", source, scheme, count)
	} else {
		fmt.Printf("Paleta extraída para %s (esquema %s).\n", source, scheme)
	}
	return nil
}
