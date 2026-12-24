package main

import (
	"bytes"
	"context"
	"crypto/sha1"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"math"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"

	"caparazon/backend/internal/wallpaper"
)

const (
	pluginID          = "org.caparazon.shell.wallpaper"
	imagePluginID     = "org.kde.image"
	defaultTransition = "fade"
	defaultDuration   = 300
	minDuration       = 200
	maxDuration       = 1500
	defaultFillMode   = 2
)

var transitions = map[string]bool{"fade": true, "zoom": true, "slide": true}

var imageExtensions = map[string]bool{
	".jpg": true, ".jpeg": true, ".png": true, ".webp": true,
	".bmp": true, ".tif": true, ".tiff": true, ".svg": true, ".avif": true,
}
var animatedExtensions = map[string]bool{".gif": true}
var videoExtensions = map[string]bool{
	".mp4": true, ".webm": true, ".mov": true, ".avi": true,
	".mkv": true, ".m4v": true,
}
var dbusTools = []string{"qdbus6", "gdbus", "dbus-send"}

// ---------------------------------------------------------------------------
// Entorno y normalización
// ---------------------------------------------------------------------------

func truthyString(value string) bool {
	switch strings.ToLower(strings.TrimSpace(value)) {
	case "1", "true", "yes", "on", "si", "sí":
		return true
	}
	return false
}

func truthyAny(value any) bool {
	switch typed := value.(type) {
	case bool:
		return typed
	case float64:
		return typed != 0
	case int:
		return typed != 0
	case string:
		return truthyString(typed)
	default:
		return false
	}
}

func envHome() string {
	if home := os.Getenv("HOME"); home != "" {
		return wallpaper.ExpandUser(home)
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return ""
	}
	return home
}

func envConfigHome() string {
	if value := strings.TrimSpace(os.Getenv("XDG_CONFIG_HOME")); value != "" {
		return wallpaper.ExpandUser(value)
	}
	return filepath.Join(envHome(), ".config")
}

func envDataHome() string {
	if value := strings.TrimSpace(os.Getenv("XDG_DATA_HOME")); value != "" {
		return wallpaper.ExpandUser(value)
	}
	return filepath.Join(envHome(), ".local", "share")
}

func dataDirs() []string {
	dirs := []string{envDataHome()}
	raw, exists := os.LookupEnv("XDG_DATA_DIRS")
	if !exists {
		raw = "/usr/local/share:/usr/share"
	}
	seen := map[string]bool{dirs[0]: true}
	for _, item := range strings.Split(raw, ":") {
		item = strings.TrimSpace(item)
		if item == "" {
			continue
		}
		path := wallpaper.ExpandUser(item)
		if seen[path] {
			continue
		}
		seen[path] = true
		dirs = append(dirs, path)
	}
	return dirs
}

func disabled() bool {
	return truthyString(os.Getenv("CAPARAZON_NO_KDE_WALLPAPER"))
}

func isPlasmaSession() bool {
	desktops := strings.ToUpper(strings.Join([]string{
		os.Getenv("XDG_CURRENT_DESKTOP"),
		os.Getenv("XDG_SESSION_DESKTOP"),
	}, " "))
	if strings.Contains(desktops, "NIRI") {
		return false
	}
	if strings.Contains(desktops, "KDE") || strings.Contains(desktops, "PLASMA") {
		return true
	}
	return truthyString(os.Getenv("KDE_FULL_SESSION"))
}

func normalizeTransitionString(value string) string {
	raw := strings.ToLower(strings.TrimSpace(value))
	if transitions[raw] {
		return raw
	}
	return defaultTransition
}

func stringifyValue(value any) string {
	if value == nil {
		return ""
	}
	switch typed := value.(type) {
	case string:
		return typed
	case bool:
		if typed {
			return "True"
		}
		return "False"
	case float64:
		if typed == math.Trunc(typed) {
			return strconv.FormatInt(int64(typed), 10)
		}
		return strconv.FormatFloat(typed, 'g', -1, 64)
	default:
		return fmt.Sprintf("%v", typed)
	}
}

func normalizeTransitionAny(value any) string {
	text := stringifyValue(value)
	return normalizeTransitionString(text)
}

func clampInt(value, low, high int) int {
	if value < low {
		return low
	}
	if value > high {
		return high
	}
	return value
}

func clampDurationAny(value any, hasValue bool, fallback int) int {
	base := defaultDuration
	if fallback != 0 {
		base = fallback
	}
	base = clampInt(base, minDuration, maxDuration)
	if !hasValue || value == nil {
		return base
	}
	if text, ok := value.(string); ok {
		if text == "" {
			return base
		}
		parsed, err := strconv.ParseFloat(text, 64)
		if err != nil || math.IsNaN(parsed) || math.IsInf(parsed, 0) {
			return base
		}
		return clampInt(int(math.RoundToEven(parsed)), minDuration, maxDuration)
	}
	switch typed := value.(type) {
	case bool:
		return base
	case float64:
		if math.IsNaN(typed) || math.IsInf(typed, 0) {
			return base
		}
		return clampInt(int(math.RoundToEven(typed)), minDuration, maxDuration)
	case int:
		return clampInt(typed, minDuration, maxDuration)
	default:
		parsed, err := strconv.ParseFloat(strings.TrimSpace(stringifyValue(value)), 64)
		if err != nil {
			return base
		}
		return clampInt(int(math.RoundToEven(parsed)), minDuration, maxDuration)
	}
}

func normalizeBoolArg(raw string, present bool, fallback bool) bool {
	if !present || raw == "" {
		return fallback
	}
	return truthyString(raw)
}

func normalizePathValue(raw any) string {
	value := ""
	if raw != nil {
		switch typed := raw.(type) {
		case string:
			value = typed
		case bool:
			if typed {
				value = "True"
			}
		case float64:
			if typed != 0 {
				value = stringifyValue(typed)
			}
		default:
			value = stringifyValue(raw)
		}
	}
	value = strings.TrimSpace(value)
	if value == "" {
		return ""
	}
	if strings.HasPrefix(value, "file://") {
		rest := strings.TrimPrefix(value, "file://")
		pathPart := ""
		if strings.HasPrefix(rest, "/") {
			pathPart = rest
		} else if slash := strings.Index(rest, "/"); slash >= 0 {
			pathPart = rest[slash:]
		}
		if decoded, err := url.PathUnescape(pathPart); err == nil {
			value = decoded
		} else {
			value = pathPart
		}
	}
	return wallpaper.ExpandUser(value)
}

func pythonSuffix(path string) string {
	base := filepath.Base(strings.TrimSpace(path))
	index := strings.LastIndex(base, ".")
	if index <= 0 || index == len(base)-1 {
		return ""
	}
	return strings.ToLower(base[index:])
}

func kindFor(path string) string {
	suffix := pythonSuffix(path)
	if videoExtensions[suffix] {
		return "video"
	}
	if animatedExtensions[suffix] {
		return "animated"
	}
	return "image"
}

func cacheRoot() string {
	if value := strings.TrimSpace(os.Getenv("XDG_CACHE_HOME")); value != "" {
		return filepath.Join(wallpaper.ExpandUser(value), "caparazon")
	}
	return filepath.Join(envHome(), ".cache", "caparazon")
}

func pluginInstalled() bool {
	for _, directory := range dataDirs() {
		uiDir := filepath.Join(directory, "plasma", "wallpapers", pluginID, "contents", "ui")
		packageDir := filepath.Dir(filepath.Dir(uiDir))
		if isRegularFile(filepath.Join(packageDir, "metadata.json")) &&
			isRegularFile(filepath.Join(uiDir, "main.qml")) {
			return true
		}
	}
	return false
}

func isRegularFile(path string) bool {
	info, err := os.Stat(path)
	if err != nil {
		return false
	}
	return info.Mode().IsRegular()
}

func isValidImage(path string) bool {
	info, err := os.Stat(path)
	if err != nil {
		return false
	}
	return info.Mode().IsRegular() &&
		info.Size() > 0 &&
		imageExtensions[pythonSuffix(path)]
}

func previousStaticFrame(source, cacheDir string) string {
	realSource := source
	if abs, err := filepath.Abs(source); err == nil {
		realSource = abs
	}
	if resolved, err := filepath.EvalSymlinks(realSource); err == nil {
		realSource = resolved
	}
	sum := sha1.Sum([]byte(realSource))
	key := hex.EncodeToString(sum[:])
	frames := filepath.Join(cacheDir, "wallpapers", "frames")
	thumbs := filepath.Join(cacheDir, "wallpapers", "thumbs")
	preferred := []string{}
	for _, suffix := range []string{".png", ".jpg", ".jpeg", ".webp"} {
		preferred = append(preferred, filepath.Join(frames, key+suffix))
	}
	for _, suffix := range []string{".jpg", ".jpeg", ".png", ".webp"} {
		preferred = append(preferred, filepath.Join(thumbs, key+suffix))
	}
	for _, candidate := range preferred {
		if isValidImage(candidate) {
			return candidate
		}
	}
	candidates := []string{}
	for _, folder := range []string{frames, thumbs} {
		entries, err := os.ReadDir(folder)
		if err != nil {
			continue
		}
		for _, entry := range entries {
			candidate := filepath.Join(folder, entry.Name())
			if isValidImage(candidate) {
				candidates = append(candidates, candidate)
			}
		}
	}
	if len(candidates) == 0 {
		return ""
	}
	sort.SliceStable(candidates, func(i, j int) bool {
		left, leftErr := os.Stat(candidates[i])
		right, rightErr := os.Stat(candidates[j])
		if leftErr != nil || rightErr != nil {
			return false
		}
		return left.ModTime().UnixNano() > right.ModTime().UnixNano()
	})
	return candidates[0]
}

func extractStaticFrame(path, cacheDir string) (string, string) {
	if kindFor(path) == "image" {
		return path, ""
	}
	fallback := func(message string) (string, string) {
		previous := previousStaticFrame(path, cacheDir)
		if previous != "" {
			return previous, ""
		}
		return "", message
	}
	result, err := wallpaper.Frame(path, cacheDir, "")
	if err != nil {
		return fallback(err.Error())
	}
	if result.Path == "" || !isRegularFile(result.Path) {
		return fallback("el primer fotograma extraído no existe")
	}
	return result.Path, ""
}

// ---------------------------------------------------------------------------
// Configuración y plan de evaluateScript
// ---------------------------------------------------------------------------

func readConfig(path string) map[string]any {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil
	}
	var data any
	if err := json.Unmarshal(raw, &data); err != nil {
		return nil
	}
	object, ok := data.(map[string]any)
	if !ok {
		return nil
	}
	return object
}

type jsEntry struct {
	key   string
	value any
}

func jsonText(value any) string {
	data, err := wallpaper.MarshalCompact(value)
	if err != nil {
		return "null"
	}
	return string(data)
}

func jsObject(values []jsEntry) string {
	lines := make([]string, 0, len(values))
	for _, item := range values {
		lines = append(lines, "    "+jsonText(item.key)+": "+jsonText(item.value))
	}
	return "{\n" + strings.Join(lines, ",\n") + "\n}"
}

func buildEvaluateScript(plugin string, values []jsEntry) string {
	const template = `// Caparazón Shell: aplica el fondo a todos los escritorios y actividades.
var caparazonPlugin = __PLUGIN__;
var caparazonValues = __VALUES__;
var caparazonGroup = ["Wallpaper", caparazonPlugin, "General"];
var caparazonSeen = [];

function caparazonApplyDesktop(desktop) {
    if (!desktop)
        return;
    for (var seenIndex = 0; seenIndex < caparazonSeen.length; ++seenIndex) {
        if (caparazonSeen[seenIndex] === desktop)
            return;
    }
    caparazonSeen.push(desktop);
    desktop.wallpaperPlugin = caparazonPlugin;
    desktop.currentConfigGroup = caparazonGroup;
    for (var key in caparazonValues) {
        if (Object.prototype.hasOwnProperty.call(caparazonValues, key))
            desktop.writeConfig(key, caparazonValues[key]);
    }
    if (typeof desktop.reloadConfig === "function")
        desktop.reloadConfig();
}

try {
    if (typeof activities === "function") {
        var caparazonActivities = activities();
        if (typeof desktopsForActivity === "function") {
            for (var ai = 0; ai < caparazonActivities.length; ++ai) {
                var activityDesktops = desktopsForActivity(caparazonActivities[ai]);
                for (var aj = 0; aj < activityDesktops.length; ++aj)
                    caparazonApplyDesktop(activityDesktops[aj]);
            }
        }
    }
} catch (error) {}

try {
    var caparazonDesktops = desktops();
    for (var di = 0; di < caparazonDesktops.length; ++di)
        caparazonApplyDesktop(caparazonDesktops[di]);
} catch (error) {}
`
	valuesJS := jsObject(values)
	pluginJS := jsonText(plugin)
	script := strings.Replace(template, "__PLUGIN__", pluginJS, 1)
	script = strings.Replace(script, "__VALUES__", valuesJS, 1)
	return script
}

type plan struct {
	plugin string
	kind   string
	values []jsEntry
	script string
}

func buildPlan(path string, transition string, durationMs int, kenBurns bool, pluginAvailable bool, fillMode int) *plan {
	kind := kindFor(path)
	if pluginAvailable {
		values := []jsEntry{
			{"Path", path},
			{"Transition", normalizeTransitionString(transition)},
			{"DurationMs", clampDurationAny(durationMs, true, defaultDuration)},
			{"KenBurns", kenBurns},
			{"FillMode", fillMode},
			{"Transparent", false},
		}
		return &plan{
			plugin: pluginID,
			kind:   kind,
			values: values,
			script: buildEvaluateScript(pluginID, values),
		}
	}
	if kind == "video" {
		return nil
	}
	values := []jsEntry{
		{"Image", path},
		{"FillMode", fillMode},
		{"PreviewImage", "null"},
		{"ForceImageAnimation", kind == "animated"},
	}
	return &plan{
		plugin: imagePluginID,
		kind:   kind,
		values: values,
		script: buildEvaluateScript(imagePluginID, values),
	}
}

// ---------------------------------------------------------------------------
// D-Bus
// ---------------------------------------------------------------------------

func buildDbusCommand(tool, executable, script string) ([]string, error) {
	switch tool {
	case "qdbus6":
		return []string{
			executable,
			"org.kde.plasmashell",
			"/PlasmaShell",
			"org.kde.PlasmaShell.evaluateScript",
			script,
		}, nil
	case "gdbus":
		return []string{
			executable,
			"call",
			"--session",
			"--dest",
			"org.kde.plasmashell",
			"--object-path",
			"/PlasmaShell",
			"--method",
			"org.kde.PlasmaShell.evaluateScript",
			jsonText(script),
		}, nil
	case "dbus-send":
		return []string{
			executable,
			"--session",
			"--dest=org.kde.plasmashell",
			"--type=method_call",
			"--print-reply",
			"/PlasmaShell",
			"org.kde.PlasmaShell.evaluateScript",
			"string:" + script,
		}, nil
	default:
		return nil, fmt.Errorf("herramienta D-Bus desconocida: %s", tool)
	}
}

func findExecutable(name string) string {
	searchPath := os.Getenv("PATH")
	if searchPath == "" {
		searchPath = "/bin:/usr/bin"
	}
	for _, directory := range filepath.SplitList(searchPath) {
		if directory == "" {
			directory = "."
		}
		candidate := filepath.Join(directory, name)
		info, err := os.Stat(candidate)
		if err != nil {
			continue
		}
		if info.Mode().IsRegular() && info.Mode().Perm()&0o111 != 0 {
			return candidate
		}
	}
	return ""
}

type dbusTool struct {
	name       string
	executable string
}

func candidateDbusTools() []dbusTool {
	found := []dbusTool{}
	for _, tool := range dbusTools {
		if executable := findExecutable(tool); executable != "" {
			found = append(found, dbusTool{tool, executable})
		}
	}
	return found
}

type evalResult struct {
	ok     bool
	tool   string
	stdout string
	stderr string
	errMsg string
}

func evaluateScript(script string, timeout time.Duration) evalResult {
	tools := candidateDbusTools()
	if len(tools) == 0 {
		return evalResult{errMsg: "no hay qdbus6, gdbus ni dbus-send en PATH"}
	}
	errorsList := []string{}
	for _, tool := range tools {
		command, err := buildDbusCommand(tool.name, tool.executable, script)
		if err != nil {
			errorsList = append(errorsList, fmt.Sprintf("%s: %v", tool.name, err))
			continue
		}
		ctx, cancel := context.WithTimeout(context.Background(), timeout)
		cmd := exec.CommandContext(ctx, command[0], command[1:]...)
		var stdout, stderr bytes.Buffer
		cmd.Stdout = &stdout
		cmd.Stderr = &stderr
		runErr := cmd.Run()
		if ctx.Err() != nil {
			cancel()
			errorsList = append(errorsList, fmt.Sprintf("%s: %v", tool.name, ctx.Err()))
			continue
		}
		cancel()
		if runErr != nil {
			var exitErr *exec.ExitError
			if !asExitError(runErr, &exitErr) {
				errorsList = append(errorsList, fmt.Sprintf("%s: %v", tool.name, runErr))
				continue
			}
			detail := strings.TrimSpace(stderr.String())
			if detail == "" {
				detail = strings.TrimSpace(stdout.String())
			}
			message := fmt.Sprintf("%s: código %d", tool.name, exitErr.ExitCode())
			if detail != "" {
				message += fmt.Sprintf(" (%s)", detail)
			}
			errorsList = append(errorsList, message)
			continue
		}
		return evalResult{
			ok:     true,
			tool:   tool.name,
			stdout: stdout.String(),
			stderr: stderr.String(),
		}
	}
	return evalResult{errMsg: strings.Join(errorsList, "; ")}
}

func asExitError(err error, target **exec.ExitError) bool {
	if exitErr, ok := err.(*exec.ExitError); ok {
		*target = exitErr
		return true
	}
	return false
}

// ---------------------------------------------------------------------------
// CLI
// ---------------------------------------------------------------------------

type options struct {
	configSet     bool
	config        string
	pathSet       bool
	path          string
	transitionSet bool
	transition    string
	durationSet   bool
	durationRaw   string
	kenBurnsSet   bool
	kenBurnsRaw   string
	fillMode      string
	printScript   bool
	cacheSet      bool
	cache         string
	dryRun        bool
}

func parseArgs(argv []string) (options, error) {
	result := options{fillMode: strconv.Itoa(defaultFillMode)}
	for i := 0; i < len(argv); i++ {
		arg := argv[i]
		if !strings.HasPrefix(arg, "--") {
			return result, fmt.Errorf("argumento no reconocido: %s", arg)
		}
		name := arg
		value := ""
		hasValue := false
		if index := strings.Index(arg, "="); index >= 0 {
			name = arg[:index]
			value = arg[index+1:]
			hasValue = true
		}
		takeValue := func() (string, error) {
			if hasValue {
				return value, nil
			}
			if i+1 >= len(argv) {
				return "", fmt.Errorf("falta el valor de %s", name)
			}
			i++
			return argv[i], nil
		}
		switch name {
		case "--config":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.configSet = true
			result.config = raw
		case "--path":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.pathSet = true
			result.path = raw
		case "--transition":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.transitionSet = true
			result.transition = raw
		case "--duration-ms":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.durationSet = true
			result.durationRaw = raw
		case "--ken-burns":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.kenBurnsSet = true
			result.kenBurnsRaw = raw
		case "--fill-mode":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.fillMode = raw
		case "--cache":
			raw, err := takeValue()
			if err != nil {
				return result, err
			}
			result.cacheSet = true
			result.cache = raw
		case "--print-script":
			if hasValue {
				return result, fmt.Errorf("%s no admite valor", name)
			}
			result.printScript = true
		case "--dry-run":
			if hasValue {
				return result, fmt.Errorf("%s no admite valor", name)
			}
			result.dryRun = true
		default:
			return result, fmt.Errorf("argumento no reconocido: %s", arg)
		}
	}
	return result, nil
}

type request struct {
	path            string
	sourcePath      string
	staticFrame     bool
	transition      string
	durationMs      int
	kenBurns        bool
	fillMode        int
	pluginAvailable bool
}

func resolveRequest(opts options) (*request, int) {
	if disabled() || !isPlasmaSession() {
		return nil, 0
	}
	configPath := filepath.Join(envConfigHome(), "caparazon", "wallpaper.json")
	if opts.config != "" {
		configPath = wallpaper.ExpandUser(opts.config)
	}
	config := readConfig(configPath)

	path := ""
	explicitPath := opts.pathSet
	if explicitPath {
		path = normalizePathValue(opts.path)
	} else {
		if config == nil {
			return nil, 0
		}
		enabled, ok := config["enabled"].(bool)
		if !ok || !enabled {
			return nil, 0
		}
		path = normalizePathValue(config["current"])
	}
	if path == "" {
		return nil, 0
	}
	if !isRegularFile(path) {
		fmt.Fprintf(os.Stderr, "kde-wallpaper-sync: el fondo no existe o no es un archivo: %s\n", path)
		return nil, 1
	}

	var transition string
	var duration int
	var kenBurns bool
	if explicitPath {
		rawTransition := any(nil)
		if opts.transitionSet {
			rawTransition = opts.transition
		} else if config != nil {
			rawTransition = config["transition"]
		}
		transition = normalizeTransitionAny(rawTransition)

		durationFallback := defaultDuration
		var durationValue any = nil
		hasDuration := false
		if opts.durationSet {
			durationValue = opts.durationRaw
			hasDuration = true
		} else if config != nil {
			if value, ok := config["transitionMs"]; ok {
				durationValue = value
				hasDuration = true
			}
		}
		duration = clampDurationAny(durationValue, hasDuration, durationFallback)

		configKenBurns := false
		if config != nil {
			configKenBurns = truthyAny(config["kenBurns"])
		}
		kenBurns = normalizeBoolArg(opts.kenBurnsRaw, opts.kenBurnsSet, configKenBurns)
	} else {
		rawTransition := any(nil)
		if opts.transitionSet {
			rawTransition = opts.transition
		} else if config != nil {
			rawTransition = config["transition"]
		}
		transition = normalizeTransitionAny(rawTransition)

		var durationValue any = nil
		hasDuration := false
		if opts.durationSet {
			durationValue = opts.durationRaw
			hasDuration = true
		} else if config != nil {
			if value, ok := config["transitionMs"]; ok {
				durationValue = value
				hasDuration = true
			}
		}
		duration = clampDurationAny(durationValue, hasDuration, defaultDuration)

		configKenBurns := false
		if config != nil {
			if value, ok := config["kenBurns"].(bool); ok {
				configKenBurns = value
			}
		}
		kenBurns = normalizeBoolArg(opts.kenBurnsRaw, opts.kenBurnsSet, configKenBurns)
	}

	fillMode := defaultFillMode
	if parsed, err := strconv.Atoi(strings.TrimSpace(opts.fillMode)); err == nil {
		fillMode = parsed
	}

	originalPath := path
	available := pluginInstalled()
	cache := cacheRoot()
	if opts.cache != "" {
		cache = wallpaper.ExpandUser(opts.cache)
	}
	staticPath, frameError := extractStaticFrame(path, cache)
	if frameError != "" {
		fmt.Fprintf(
			os.Stderr,
			"kde-wallpaper-sync: no se pudo preparar el fondo fijo de %s: %s\n",
			filepath.Base(originalPath),
			frameError,
		)
		return nil, 1
	}
	return &request{
		path:            staticPath,
		sourcePath:      originalPath,
		staticFrame:     staticPath != originalPath,
		transition:      transition,
		durationMs:      duration,
		kenBurns:        kenBurns,
		fillMode:        fillMode,
		pluginAvailable: available,
	}, 0
}

func main() {
	code := run(os.Args[1:])
	os.Exit(code)
}

func run(argv []string) int {
	opts, err := parseArgs(argv)
	if err != nil {
		fmt.Fprintf(os.Stderr, "kde-wallpaper-sync: %v\n", err)
		return 2
	}
	req, noopCode := resolveRequest(opts)
	if req == nil {
		return noopCode
	}
	planned := buildPlan(
		req.path,
		req.transition,
		req.durationMs,
		req.kenBurns,
		req.pluginAvailable,
		req.fillMode,
	)
	if planned == nil {
		fmt.Fprintln(os.Stderr, "kde-wallpaper-sync: el plugin de Caparazón no está instalado y org.kde.image no reproduce vídeo; no se toca el fondo de KDE")
		if !opts.printScript && !opts.dryRun {
			if err := applyLockScreenConfig(envConfigHome(), buildLockScreenPlan(req)); err != nil {
				fmt.Fprintf(os.Stderr, "kde-wallpaper-sync: no se pudo actualizar la pantalla de bloqueo: %v\n", err)
				return 1
			}
		}
		return 0
	}
	if opts.printScript {
		fmt.Fprint(os.Stdout, planned.script)
		return 0
	}
	if opts.dryRun {
		fmt.Printf(
			"kde-wallpaper-sync: %s -> %s (%s, %s, %d ms)\n",
			planned.plugin,
			req.path,
			planned.kind,
			req.transition,
			req.durationMs,
		)
		if lockPlan := buildLockScreenPlan(req); lockPlan != nil {
			fmt.Printf(
				"kde-wallpaper-sync: bloqueo -> %s (ForceImageAnimation=%t)\n",
				lockPlan.imageURL,
				lockPlan.animated,
			)
		}
		return 0
	}
	result := evaluateScript(planned.script, 10*time.Second)
	if !result.ok {
		message := result.errMsg
		if message == "" {
			message = "error desconocido"
		}
		fmt.Fprintf(os.Stderr, "kde-wallpaper-sync: no se pudo aplicar el fondo a Plasma: %s\n", message)
		return 1
	}
	if err := applyLockScreenConfig(envConfigHome(), buildLockScreenPlan(req)); err != nil {
		fmt.Fprintf(os.Stderr, "kde-wallpaper-sync: no se pudo actualizar la pantalla de bloqueo: %v\n", err)
		return 1
	}
	fmt.Printf(
		"kde-wallpaper-sync: %s -> %s (%s, %s, %d ms)\n",
		planned.plugin,
		req.path,
		planned.kind,
		req.transition,
		req.durationMs,
	)
	return 0
}
