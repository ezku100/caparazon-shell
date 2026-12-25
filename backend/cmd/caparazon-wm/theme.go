package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

const defaultIconTheme = "Papirus-Dark"
const defaultCursorTheme = "breeze_cursors"
const defaultKeyboardLayout = "us"

// --- tema de iconos ---------------------------------------------------------

func iconThemeDirs() []string {
	dataDirs := os.Getenv("XDG_DATA_DIRS")
	if dataDirs == "" {
		dataDirs = "/usr/local/share:/usr/share"
	}
	var dirs []string
	for _, entry := range strings.Split(dataDirs, ":") {
		if entry != "" {
			dirs = append(dirs, filepath.Join(entry, "icons"))
		}
	}
	dirs = append(dirs, filepath.Join(kdeutil.DataHome(), "icons"))
	dirs = append(dirs, filepath.Join(kdeutil.Home(), ".icons"))
	return dirs
}

func installedIconThemes() []string {
	names := map[string]bool{}
	for _, dir := range iconThemeDirs() {
		entries, err := os.ReadDir(dir)
		if err != nil {
			continue
		}
		for _, entry := range entries {
			if entry.IsDir() {
				if info, err := os.Stat(filepath.Join(dir, entry.Name(), "index.theme")); err == nil && !info.IsDir() {
					names[entry.Name()] = true
				}
			}
		}
	}
	list := make([]string, 0, len(names))
	for name := range names {
		list = append(list, name)
	}
	sort.Strings(list)
	return list
}

func iconThemeInherits(name string) []string {
	for _, dir := range iconThemeDirs() {
		index := filepath.Join(dir, name, "index.theme")
		raw, err := os.ReadFile(index)
		if err != nil {
			continue
		}
		for _, line := range strings.Split(string(raw), "\n") {
			stripped := strings.TrimSpace(strings.TrimSuffix(line, "\r"))
			if strings.HasPrefix(strings.ToLower(stripped), "inherits=") {
				value := stripped[strings.Index(stripped, "=")+1:]
				var result []string
				for _, part := range strings.Split(value, ",") {
					if trimmed := strings.TrimSpace(part); trimmed != "" {
						result = append(result, trimmed)
					}
				}
				return result
			}
		}
		return nil
	}
	return nil
}

func iconThemeSearchOrder(name string) []string {
	order := []string{}
	seen := map[string]bool{}
	var visit func(string)
	visit = func(theme string) {
		if theme == "" || seen[theme] {
			return
		}
		seen[theme] = true
		order = append(order, theme)
		for _, parent := range iconThemeInherits(theme) {
			visit(parent)
		}
	}
	visit(name)
	visit("hicolor")
	return order
}

func iconThemePreview(theme string) string {
	for _, dir := range iconThemeDirs() {
		root := filepath.Join(dir, theme)
		info, err := os.Stat(root)
		if err != nil || !info.IsDir() {
			continue
		}
		for _, suffix := range []string{".png", ".svg", ".xpm"} {
			candidate := filepath.Join(root, theme+suffix)
			if info, err := os.Stat(candidate); err == nil && !info.IsDir() {
				return candidate
			}
		}
		entries, err := os.ReadDir(root)
		if err != nil {
			continue
		}
		var images []string
		for _, entry := range entries {
			if entry.IsDir() {
				continue
			}
			ext := strings.ToLower(filepath.Ext(entry.Name()))
			if ext == ".png" || ext == ".svg" {
				images = append(images, filepath.Join(root, entry.Name()))
			}
		}
		sort.Strings(images)
		if len(images) > 0 {
			return images[0]
		}
	}
	return ""
}

func iconThemeState() map[string]any {
	configured := strings.TrimSpace(kdeutil.KConfigRead("kdeglobals", "Icons", "Theme"))
	themes := installedIconThemes()
	current := configured
	if current == "" {
		current = defaultIconTheme
	}
	previews := map[string]string{}
	for _, theme := range themes {
		previews[theme] = iconThemePreview(theme)
	}
	search := iconThemeSearchOrder(current)
	return map[string]any{
		"current":    current,
		"themes":     themes,
		"previews":   previews,
		"default":    defaultIconTheme,
		"configured": configured != "",
		"search":     search,
	}
}

func iconThemeApply(name string) int {
	if !contains(installedIconThemes(), name) {
		fmt.Fprintf(os.Stderr, "icon-theme: tema desconocido: %s\n", name)
		return 1
	}
	if !kdeutil.KConfigWrite("kdeglobals", "Icons", "Theme", name, true) {
		fmt.Fprintln(os.Stderr, "icon-theme: no se pudo escribir kdeglobals")
		return 1
	}
	if tool := kdeutil.Which("plasma-apply-icontheme"); tool != "" {
		_ = kdeutil.Run(tool, name)
	}
	return 0
}

// --- tema de cursor ---------------------------------------------------------

func cursorThemeDirs() []string {
	dataDirs := os.Getenv("XDG_DATA_DIRS")
	if dataDirs == "" {
		dataDirs = "/usr/local/share:/usr/share"
	}
	var dirs []string
	for _, entry := range strings.Split(dataDirs, ":") {
		if entry != "" {
			dirs = append(dirs, filepath.Join(entry, "icons"))
		}
	}
	dirs = append(dirs, filepath.Join(kdeutil.DataHome(), "icons"))
	dirs = append(dirs, filepath.Join(kdeutil.Home(), ".icons"))
	dirs = append(dirs, filepath.Join(kdeutil.Home(), ".cursors"))
	return dirs
}

func installedCursorThemes() []string {
	names := map[string]bool{}
	for _, dir := range cursorThemeDirs() {
		entries, err := os.ReadDir(dir)
		if err != nil {
			continue
		}
		for _, entry := range entries {
			if entry.IsDir() {
				if info, err := os.Stat(filepath.Join(dir, entry.Name(), "cursors")); err == nil && info.IsDir() {
					names[entry.Name()] = true
				}
			}
		}
	}
	list := make([]string, 0, len(names))
	for name := range names {
		list = append(list, name)
	}
	sort.Strings(list)
	return list
}

func cursorThemeState() map[string]any {
	configured := strings.TrimSpace(kdeutil.KConfigRead("kdeglobals", "Cursor", "theme"))
	current := configured
	if current == "" {
		current = defaultCursorTheme
	}
	return map[string]any{
		"current":    current,
		"themes":     installedCursorThemes(),
		"default":    defaultCursorTheme,
		"configured": configured != "",
	}
}

func cursorThemeApply(name string) int {
	if !contains(installedCursorThemes(), name) {
		fmt.Fprintf(os.Stderr, "cursor-theme: tema desconocido: %s\n", name)
		return 1
	}
	applied := false
	if tool := kdeutil.Which("plasma-apply-cursortheme"); tool != "" {
		if kdeutil.Run(tool, name).Code == 0 {
			applied = true
		}
	}
	if !applied {
		if !kdeutil.KConfigWrite("kdeglobals", "Cursor", "theme", name, true) {
			fmt.Fprintln(os.Stderr, "cursor-theme: no se pudo escribir kdeglobals")
			return 1
		}
	}
	return 0
}

// --- idioma de teclado ------------------------------------------------------

type layoutOption struct {
	Layout  string `json:"layout"`
	Variant string `json:"variant"`
	Label   string `json:"label"`
}

type layoutLanguage struct {
	Label   string         `json:"label"`
	Options []layoutOption `json:"options"`
}

func keyboardLayoutCatalog() []layoutLanguage {
	return []layoutLanguage{
		{"Español", []layoutOption{
			{"es", "", "España"},
			{"latam", "", "Latinoamérica"},
		}},
		{"Inglés", []layoutOption{
			{"us", "", "EE. UU."},
			{"us", "intl", "EE. UU., internacional"},
			{"gb", "", "Reino Unido"},
		}},
		{"Portugués", []layoutOption{
			{"br", "", "Brasil"},
			{"pt", "", "Portugal"},
		}},
		{"Francés", []layoutOption{
			{"fr", "", "Francia"},
			{"fr", "ca", "Canadá"},
		}},
		{"Alemán", []layoutOption{{"de", "", "Alemania"}}},
		{"Italiano", []layoutOption{{"it", "", "Italia"}}},
		{"Japonés", []layoutOption{{"jp", "", "Japón"}}},
	}
}

func keyboardLayoutLabel(layout, variant string) string {
	for _, language := range keyboardLayoutCatalog() {
		for _, option := range language.Options {
			if option.Layout == layout && option.Variant == variant {
				return language.Label + " · " + option.Label
			}
		}
	}
	if variant != "" {
		return fmt.Sprintf("Personalizada: %s/%s", layout, variant)
	}
	return fmt.Sprintf("Personalizada: %s", layout)
}

func keyboardLayoutKnown(layout, variant string) bool {
	for _, language := range keyboardLayoutCatalog() {
		for _, option := range language.Options {
			if option.Layout == layout && option.Variant == variant {
				return true
			}
		}
	}
	return false
}

func keyboardLayoutState() map[string]any {
	rawLayouts := strings.TrimSpace(kdeutil.KConfigRead("kxkbrc", "Layout", "LayoutList"))
	rawVariants := strings.TrimSpace(kdeutil.KConfigRead("kxkbrc", "Layout", "VariantList"))
	configuredLayout := ""
	configuredVariant := ""
	if rawLayouts != "" {
		parts := strings.Split(rawLayouts, ",")
		configuredLayout = strings.TrimSpace(parts[0])
	}
	if rawVariants != "" {
		parts := strings.Split(rawVariants, ",")
		configuredVariant = strings.TrimSpace(parts[0])
	}
	layout := configuredLayout
	if layout == "" {
		layout = defaultKeyboardLayout
	}
	return map[string]any{
		"layout":     layout,
		"variant":    configuredVariant,
		"label":      keyboardLayoutLabel(layout, configuredVariant),
		"configured": configuredLayout != "",
		"languages":  keyboardLayoutCatalog(),
	}
}

func keyboardLayoutApply(layout, variant string) int {
	if !keyboardLayoutKnown(layout, variant) {
		fmt.Fprintf(os.Stderr, "keyboard-layout: combinación desconocida: %s/%s\n", layout, variant)
		return 1
	}
	ok := kdeutil.KConfigWrite("kxkbrc", "Layout", "LayoutList", layout, true) &&
		kdeutil.KConfigWrite("kxkbrc", "Layout", "VariantList", variant, true) &&
		kdeutil.KConfigWrite("kxkbrc", "Layout", "Use", "true", true)
	if !ok {
		fmt.Fprintln(os.Stderr, "keyboard-layout: no se pudo escribir kxkbrc")
		return 1
	}
	if qdbus := kdeutil.Which("qdbus6"); qdbus != "" {
		// Plasma recarga el layout en caliente cuando el servicio de teclado
		// está presente; si no, el siguiente arranque de sesión lo aplica.
		_ = kdeutil.Run(qdbus, "org.kde.keyboard", "/Layouts", "org.kde.keyboard.Layouts.setLayout", layout)
	}
	return 0
}

// --- ajustes visuales y de comportamiento -----------------------------------

func windowStyleState() map[string]any {
	readInt := func(key string, fallback int) int {
		raw := strings.TrimSpace(kdeutil.KConfigRead("caparazonwmrc", "Windows", key))
		if raw == "" {
			return fallback
		}
		value, err := strconv.Atoi(raw)
		if err != nil {
			return fallback
		}
		return value
	}
	borderAuto := true
	rawAuto := strings.ToLower(strings.TrimSpace(kdeutil.KConfigRead("caparazonwmrc", "Windows", "BorderAuto")))
	if rawAuto == "false" || rawAuto == "0" {
		borderAuto = false
	}
	return map[string]any{
		"cornerRadius": readInt("CornerRadius", 12),
		"gaps":         readInt("Gaps", 16),
		"borderWidth":  readInt("BorderWidth", 2),
		"borderAuto":   borderAuto,
		"borderColor":  strings.TrimSpace(kdeutil.KConfigRead("caparazonwmrc", "Windows", "BorderColor")),
		"error":        "",
	}
}

func parseBoolText(value string) (bool, bool) {
	switch strings.ToLower(strings.TrimSpace(value)) {
	case "true", "1", "yes", "on", "si", "sí":
		return true, true
	case "false", "0", "no", "off":
		return false, true
	default:
		return false, false
	}
}

var hexColorRe = regexp.MustCompile(`^#[0-9a-fA-F]{6}$`)

func splitAssignments(assignments []string) (map[string]string, bool) {
	parsed := map[string]string{}
	for _, item := range assignments {
		key, value, found := strings.Cut(item, "=")
		if !found || strings.TrimSpace(key) == "" {
			return nil, false
		}
		parsed[strings.TrimSpace(key)] = strings.TrimSpace(value)
	}
	return parsed, true
}

func windowStyleApply(assignments []string) int {
	values, ok := splitAssignments(assignments)
	if !ok || len(values) == 0 {
		fmt.Fprintln(os.Stderr, "window-style: usa clave=valor (cornerRadius, gaps, borderWidth, borderAuto, borderColor)")
		return 2
	}
	writes := map[string]string{}
	for key, value := range values {
		switch key {
		case "cornerRadius":
			n, err := strconv.Atoi(value)
			if err != nil || n < 0 || n > 64 {
				fmt.Fprintf(os.Stderr, "window-style: valor inválido para %s: %s\n", key, value)
				return 2
			}
			writes["CornerRadius"] = strconv.Itoa(n)
		case "gaps":
			n, err := strconv.Atoi(value)
			if err != nil || n < 0 || n > 128 {
				fmt.Fprintf(os.Stderr, "window-style: valor inválido para %s: %s\n", key, value)
				return 2
			}
			writes["Gaps"] = strconv.Itoa(n)
		case "borderWidth":
			n, err := strconv.Atoi(value)
			if err != nil || n < 0 || n > 16 {
				fmt.Fprintf(os.Stderr, "window-style: valor inválido para %s: %s\n", key, value)
				return 2
			}
			writes["BorderWidth"] = strconv.Itoa(n)
		case "borderAuto":
			flag, ok := parseBoolText(value)
			if !ok {
				fmt.Fprintf(os.Stderr, "window-style: valor inválido para %s: %s\n", key, value)
				return 2
			}
			writes["BorderAuto"] = strconv.FormatBool(flag)
			if flag {
				writes["BorderColor"] = ""
			}
		case "borderColor":
			if value != "" && value != "auto" && !hexColorRe.MatchString(value) {
				fmt.Fprintf(os.Stderr, "window-style: color inválido: %s\n", value)
				return 2
			}
			if value == "" || value == "auto" {
				writes["BorderAuto"] = "true"
				writes["BorderColor"] = ""
			} else {
				writes["BorderAuto"] = "false"
				writes["BorderColor"] = strings.ToLower(value)
			}
		default:
			fmt.Fprintf(os.Stderr, "window-style: clave desconocida: %s\n", key)
			return 2
		}
	}
	for key, value := range writes {
		if !kdeutil.KConfigWrite("caparazonwmrc", "Windows", key, value, true) {
			fmt.Fprintln(os.Stderr, "window-style: no se pudo escribir la configuración")
			return 1
		}
	}
	return 0
}

func windowBehaviorState() map[string]any {
	policy := strings.TrimSpace(kdeutil.KConfigRead("kwinrc", "Windows", "FocusPolicy"))
	placement := strings.TrimSpace(kdeutil.KConfigRead("kwinrc", "Windows", "Placement"))
	return map[string]any{
		"focusFollowsMouse": policy == "FocusFollowsMouse" || policy == "FocusUnderMouse",
		"centerWindows":     placement == "Centered",
		"error":             "",
	}
}

func windowBehaviorApply(assignments []string) int {
	values, ok := splitAssignments(assignments)
	if !ok || len(values) == 0 {
		fmt.Fprintln(os.Stderr, "window-behavior: usa clave=valor (focusFollowsMouse, centerWindows)")
		return 2
	}
	writes := map[string]string{}
	for key, value := range values {
		switch key {
		case "focusFollowsMouse":
			flag, ok := parseBoolText(value)
			if !ok {
				fmt.Fprintf(os.Stderr, "window-behavior: valor inválido para %s: %s\n", key, value)
				return 2
			}
			if flag {
				writes["FocusPolicy"] = "FocusFollowsMouse"
			} else {
				writes["FocusPolicy"] = "ClickToFocus"
			}
		case "centerWindows":
			flag, ok := parseBoolText(value)
			if !ok {
				fmt.Fprintf(os.Stderr, "window-behavior: valor inválido para %s: %s\n", key, value)
				return 2
			}
			if flag {
				writes["Placement"] = "Centered"
			} else {
				writes["Placement"] = "Smart"
			}
		default:
			fmt.Fprintf(os.Stderr, "window-behavior: clave desconocida: %s\n", key)
			return 2
		}
	}
	for key, value := range writes {
		if !kdeutil.KConfigWrite("kwinrc", "Windows", key, value, true) {
			fmt.Fprintln(os.Stderr, "window-behavior: no se pudo escribir kwinrc")
			return 1
		}
	}
	return 0
}

// --- app-theme (sólo lectura en KDE) ----------------------------------------

var appThemeTokens = []string{
	"surface",
	"surfaceContainerLowest",
	"surfaceContainerLow",
	"surfaceContainer",
	"surfaceContainerHigh",
	"surfaceContainerHighest",
	"fgSurface",
	"fgSurfaceVariant",
	"outline",
	"outlineVariant",
	"primary",
	"fgPrimary",
	"secondary",
	"tertiary",
	"error",
	"errorContainer",
	"fgErrorContainer",
}

var appThemeStyles = []string{"material", "oled", "perla", "ghost", "mamba-negra"}

var appThemePaletteFiles = map[string]string{
	"material":    "colors.json",
	"oled":        "colors-oled.json",
	"perla":       "colors-perla.json",
	"ghost":       "colors-ghost.json",
	"mamba-negra": "colors-mamba-negra.json",
}

func appThemeStyle() string {
	path := filepath.Join(kdeutil.ConfigHome(), "caparazon", "style.json")
	if data, err := kdeutil.ReadJSONMap(path); err == nil {
		if style, ok := data["style"].(string); ok && contains(appThemeStyles, style) {
			return style
		}
	}
	return "material"
}

func appThemeState() map[string]any {
	home := kdeutil.Home()
	configHome := kdeutil.ConfigHome()
	cacheHome := kdeutil.CacheHome()
	style := appThemeStyle()
	palettePath := filepath.Join(cacheHome, "caparazon", appThemePaletteFiles[style])
	errorText := ""
	palette := map[string]string{}
	if data, err := kdeutil.ReadJSONMap(palettePath); err != nil {
		errorText = "paleta no disponible"
	} else {
		var errors []string
		for _, name := range appThemeTokens {
			value, ok := data[name].(string)
			if !ok || !hexColorRe.MatchString(value) {
				errors = append(errors, name+" inválido")
			} else {
				palette[name] = strings.ToLower(value)
			}
		}
		if len(errors) > 0 {
			errorText = "paleta inválida: " + strings.Join(errors, ", ")
		}
	}
	selected := ""
	if data, err := kdeutil.ReadJSONMap(filepath.Join(configHome, "caparazon", "app-theme.json")); err == nil {
		if token, ok := data["token"].(string); ok && contains(appThemeTokens, token) {
			selected = token
		}
	}
	tokens := make([]map[string]string, 0, len(appThemeTokens))
	for _, name := range appThemeTokens {
		value := ""
		if errorText == "" {
			value = palette[name]
		}
		tokens = append(tokens, map[string]string{"name": name, "hex": value})
	}
	_ = home
	return map[string]any{
		"style":           style,
		"selected":        selected,
		"engineAvailable": false,
		"tokens":          tokens,
		"error":           errorText,
	}
}

// --- theme status -----------------------------------------------------------

func themeStatusPath() string {
	return filepath.Join(kdeutil.CacheHome(), "accent-theme", "niri-state.json")
}

func themeStatus() string {
	path := themeStatusPath()
	raw, err := os.ReadFile(path)
	if err != nil {
		raw, _ := json.Marshal(map[string]any{"source": nil, "status": "missing", "path": path})
		return string(raw)
	}
	var decoded map[string]any
	if json.Unmarshal(raw, &decoded) != nil || decoded == nil {
		raw, _ := json.Marshal(map[string]any{"source": nil, "status": "invalid", "path": path})
		return string(raw)
	}
	if _, ok := decoded["status"]; !ok {
		decoded["status"] = "ok"
	}
	decoded["path"] = path
	out, _ := json.Marshal(decoded)
	return string(out)
}

// --- sincronización con GTK ------------------------------------------------

func kdeThemeSync() int {
	icons := strings.TrimSpace(kdeutil.KConfigRead("kdeglobals", "Icons", "Theme"))
	cursor := strings.TrimSpace(kdeutil.KConfigRead("kdeglobals", "Cursor", "theme"))
	if icons != "" {
		for _, version := range []string{"gtk-3.0", "gtk-4.0"} {
			_ = kdeutil.WriteINIValue(filepath.Join(kdeutil.ConfigHome(), version, "settings.ini"),
				"Settings", "gtk-icon-theme-name", icons)
		}
	}
	if cursor != "" {
		for _, version := range []string{"gtk-3.0", "gtk-4.0"} {
			_ = kdeutil.WriteINIValue(filepath.Join(kdeutil.ConfigHome(), version, "settings.ini"),
				"Settings", "gtk-cursor-theme-name", cursor)
		}
	}
	return 0
}
