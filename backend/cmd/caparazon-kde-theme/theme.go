package main

import (
	"bytes"
	"compress/gzip"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

func sourceDir() string {
	if override := strings.TrimSpace(os.Getenv("CAPARAZON_KDE_SOURCE")); override != "" {
		return expandUser(override)
	}
	found := findIntegrationPath("integration/kde")
	if dirExists(found) {
		return found
	}
	// Instalación de usuario: install.sh deja los recursos en la copia de la
	// shell ($XDG_CONFIG_HOME/quickshell/caparazon/integration/kde).
	home := envHomeFromProcess()
	configBase := strings.TrimSpace(os.Getenv("XDG_CONFIG_HOME"))
	if configBase == "" {
		configBase = filepath.Join(home, ".config")
	}
	installed := filepath.Join(
		expandUser(configBase), "quickshell", "caparazon", "integration", "kde",
	)
	if dirExists(installed) {
		return installed
	}
	return found
}

func findIntegrationPath(relative string) string {
	starts := make([]string, 0, 2)
	if exe, err := os.Executable(); err == nil {
		resolved, err := filepath.EvalSymlinks(exe)
		if err == nil {
			exe = resolved
		}
		starts = append(starts, filepath.Dir(exe))
	}
	if cwd, err := os.Getwd(); err == nil {
		starts = append(starts, cwd)
	}
	for _, start := range starts {
		dir := start
		for {
			candidate := filepath.Join(dir, relative)
			if info, err := os.Stat(candidate); err == nil && info.IsDir() {
				return candidate
			}
			parent := filepath.Dir(dir)
			if parent == dir {
				break
			}
			dir = parent
		}
	}
	if len(starts) > 0 {
		return filepath.Join(starts[0], relative)
	}
	return relative
}

func appThemeFallbackTemplatesDir() string {
	if source := sourceDir(); source != "" {
		candidate := filepath.Clean(filepath.Join(source, "..", "theme", "app-theme", "templates"))
		if info, err := os.Stat(candidate); err == nil && info.IsDir() {
			return candidate
		}
	}
	return findIntegrationPath("integration/theme/app-theme/templates")
}

func canonicalChoices(variant string) map[string]string {
	info := variants[variant]
	return map[string]string{
		"icon":   info.CanonicalIcon,
		"cursor": cursorFallback,
		"sound":  soundFallback,
	}
}

func dataSearchDirs(env map[string]string) []string {
	dirs := []string{
		envDataHome(env),
		filepath.Join(envHome(env), ".local", "share"),
	}
	rawDirs := env["XDG_DATA_DIRS"]
	if rawDirs == "" {
		rawDirs = "/usr/local/share:/usr/share"
	}
	rawDirs = strings.TrimSpace(rawDirs)
	for _, entry := range strings.Split(rawDirs, ":") {
		if entry != "" {
			dirs = append(dirs, expandUser(entry))
		}
	}
	unique := make([]string, 0, len(dirs))
	for _, path := range dirs {
		seen := false
		for _, existing := range unique {
			if existing == path {
				seen = true
				break
			}
		}
		if !seen {
			unique = append(unique, path)
		}
	}
	return unique
}

func pathExists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}

func dirExists(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.IsDir()
}

func themeAvailable(dirs []string, candidate string, markers []string) bool {
	for _, base := range dirs {
		for _, marker := range markers {
			if pathExists(filepath.Join(base, candidate, marker)) {
				return true
			}
		}
	}
	return false
}

func detectChoices(variant string, env map[string]string) map[string]string {
	info := variants[variant]
	dataDirs := dataSearchDirs(env)
	iconDirs := make([]string, 0, len(dataDirs)+1)
	for _, base := range dataDirs {
		iconDirs = append(iconDirs, filepath.Join(base, "icons"))
	}
	iconDirs = append(iconDirs, filepath.Join(envHome(env), ".icons"))
	cursorDirs := iconDirs

	iconOverride := strings.TrimSpace(env["CAPARAZON_KDE_ICON_THEME"])
	cursorOverride := strings.TrimSpace(env["CAPARAZON_KDE_CURSOR_THEME"])
	soundOverride := strings.TrimSpace(env["CAPARAZON_KDE_SOUND_THEME"])

	icon := iconOverride
	if icon == "" {
		for _, candidate := range info.IconCandidates {
			if themeAvailable(iconDirs, candidate, []string{"index.theme"}) {
				icon = candidate
				break
			}
		}
	}
	if icon == "" {
		icon = iconFallback
	}

	cursor := cursorOverride
	if cursor == "" {
		for _, candidate := range cursorCandidates {
			if themeAvailable(cursorDirs, candidate, []string{"cursors"}) {
				cursor = candidate
				break
			}
		}
	}
	if cursor == "" {
		cursor = cursorFallback
	}

	sound := soundOverride
	if sound == "" {
		soundRootDirs := make([]string, 0, len(dataDirs))
		for _, base := range dataDirs {
			soundRootDirs = append(soundRootDirs, filepath.Join(base, "sounds"))
		}
		for _, candidate := range soundCandidates {
			found := false
			for _, root := range soundRootDirs {
				if dirExists(filepath.Join(root, candidate)) {
					found = true
					break
				}
			}
			if found {
				sound = candidate
				break
			}
		}
	}
	if sound == "" {
		sound = soundFallback
	}

	return map[string]string{"icon": icon, "cursor": cursor, "sound": sound}
}

func renderLookAndFeelDefaults(variant string, choices map[string]string) string {
	info := variants[variant]
	selected := canonicalChoices(variant)
	if choices != nil {
		for key, value := range choices {
			if value != "" || key == "icon" || key == "cursor" || key == "sound" {
				selected[key] = value
			}
		}
	}
	scheme := info.Scheme
	lfID := info.LookAndFeel
	return "[kdeglobals][KDE]\n" +
		"widgetStyle=Breeze\n" +
		"\n" +
		"[kdeglobals][General]\n" +
		"ColorScheme=" + scheme + "\n" +
		"\n" +
		"[kdeglobals][Icons]\n" +
		"Theme=" + selected["icon"] + "\n" +
		"\n" +
		"[kdeglobals][Sounds]\n" +
		"Theme=" + selected["sound"] + "\n" +
		"\n" +
		"[plasmarc][Theme]\n" +
		"name=" + info.PlasmaTheme + "\n" +
		"\n" +
		"[kcminputrc][Mouse]\n" +
		"cursorTheme=" + selected["cursor"] + "\n" +
		"cursorSize=24\n" +
		"\n" +
		"[kwinrc][org.kde.kdecoration2]\n" +
		"library=" + decorationLibrary + "\n" +
		"theme=" + decorationKeyPrefix + info.Decoration + "\n" +
		"\n" +
		"[ksplashrc][KSplash]\n" +
		"Engine=KSplashQML\n" +
		"Theme=" + lfID + "\n"
}

func copyFile(source, target string, mode os.FileMode) error {
	in, err := os.Open(source)
	if err != nil {
		return err
	}
	defer in.Close()
	if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
		return err
	}
	out, err := os.OpenFile(target, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, mode.Perm())
	if err != nil {
		return err
	}
	if _, err := io.Copy(out, in); err != nil {
		_ = out.Close()
		return err
	}
	if err := out.Close(); err != nil {
		return err
	}
	return os.Chmod(target, mode.Perm())
}

func copyTree(source, target string, overlay bool) error {
	info, err := os.Stat(source)
	if err != nil {
		return err
	}
	if !info.IsDir() {
		return fmt.Errorf("el origen no es un directorio: %s", source)
	}
	if err := os.MkdirAll(target, info.Mode().Perm()|0o700); err != nil {
		return err
	}
	entries, err := os.ReadDir(source)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		sourcePath := filepath.Join(source, entry.Name())
		targetPath := filepath.Join(target, entry.Name())
		entryInfo, err := os.Stat(sourcePath)
		if err != nil {
			return err
		}
		if entryInfo.IsDir() {
			if err := copyTree(sourcePath, targetPath, overlay); err != nil {
				return err
			}
			continue
		}
		if err := copyFile(sourcePath, targetPath, entryInfo.Mode().Perm()); err != nil {
			return err
		}
	}
	return nil
}

func installTree(source, target string) error {
	if !dirExists(source) {
		return newKdeThemeError("falta el directorio de origen: %s", source)
	}
	parent := filepath.Dir(target)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	tempTarget := filepath.Join(parent, "."+filepath.Base(target)+".tmp-"+itoa(os.Getpid()))
	if pathExists(tempTarget) {
		if err := os.RemoveAll(tempTarget); err != nil {
			return err
		}
	}
	success := false
	defer func() {
		if !success && pathExists(tempTarget) {
			_ = os.RemoveAll(tempTarget)
		}
	}()
	if err := copyTree(source, tempTarget, false); err != nil {
		return err
	}
	if pathExists(target) {
		if err := os.RemoveAll(target); err != nil {
			return err
		}
	}
	if err := os.Rename(tempTarget, target); err != nil {
		return err
	}
	success = true
	return nil
}

func lookAndFeelPath(dataHome, variant string) string {
	return filepath.Join(dataHome, "plasma", "look-and-feel", variants[variant].LookAndFeel)
}

func installedSchemePath(dataHome, scheme string) string {
	return filepath.Join(dataHome, "color-schemes", scheme+".colors")
}

func desktopThemePath(dataHome, themeID string) string {
	return filepath.Join(dataHome, "plasma", "desktoptheme", themeID)
}

func auroraePath(dataHome, themeID string) string {
	return filepath.Join(dataHome, "aurorae", "themes", themeID)
}

func wallpaperPluginSourceDir() string {
	return filepath.Join(sourceDir(), wallpaperPluginSrc, wallpaperPluginID)
}

func wallpaperPluginPath(dataHome string) string {
	return filepath.Join(dataHome, "plasma", "wallpapers", wallpaperPluginID)
}

func paletteIsLight(palette map[string]string) bool {
	return relativeLuminance(palette["surface"]) > 0.5
}

func variantIsLight(variant string, palette map[string]string) bool {
	if variant != "caparazon" {
		return true
	}
	return paletteIsLight(palette)
}

func colloidSourceDir() string {
	return filepath.Join(sourceDir(), colloidSourceSubdir)
}

func roleColors(palette map[string]string) map[string]string {
	p := normalizePaletteMap(palette)
	surface := p["surfaceContainer"]
	text := p["fgSurface"]
	viewHover := mixHex(p["primary"], surface, 0.88)
	return map[string]string{
		"Text":             text,
		"Background":       surface,
		"Highlight":        p["primary"],
		"ViewText":         text,
		"ViewBackground":   p["surface"],
		"ViewHover":        viewHover,
		"ViewFocus":        p["primary"],
		"ButtonText":       text,
		"ButtonBackground": p["surfaceContainerHigh"],
		"ButtonHover":      p["surfaceContainerHighest"],
		"ButtonFocus":      p["primary"],
		"HeaderBackground": p["surfaceContainer"],
		"Frame":            p["outlineVariant"],
		"NeutralText":      ensureContrast(p["secondary"], surface, text, 4.5),
		"PositiveText":     ensureContrast(p["tertiary"], surface, text, 4.5),
		"NegativeText":     ensureContrast(p["error"], surface, text, 4.5),
	}
}

var colorSchemeRuleRe = regexp.MustCompile(`\.ColorScheme-([A-Za-z]+)\s*\{[^{}]*\}`)
var cssColorHexRe = regexp.MustCompile(`(color\s*:\s*)#[0-9A-Fa-f]{3,8}`)
var cssStopColorHexRe = regexp.MustCompile(`(stop-color\s*:\s*)#[0-9A-Fa-f]{3,8}`)
var accentHexRe = regexp.MustCompile(`#[0-9A-Fa-f]{6}`)

func replacePrefixedHex(block string, pattern *regexp.Regexp, color string) string {
	return pattern.ReplaceAllStringFunc(block, func(match string) string {
		indices := pattern.FindStringSubmatchIndex(match)
		if len(indices) < 4 {
			return match
		}
		return match[indices[2]:indices[3]] + color
	})
}

func recolorSvgText(text string, palette map[string]string) string {
	p := normalizePaletteMap(palette)
	roles := roleColors(p)
	accents := map[string]string{
		"#3daee9": p["primary"],
		"#3daee6": p["primary"],
		"#3476cf": p["primary"],
		"#1e92ff": p["primary"],
		"#3281ea": p["primary"],
		"#93cee9": roles["ViewHover"],
		"#9abbe7": roles["ViewHover"],
		"#2ecc71": p["primary"],
	}

	text = colorSchemeRuleRe.ReplaceAllStringFunc(text, func(match string) string {
		sub := colorSchemeRuleRe.FindStringSubmatch(match)
		if len(sub) < 2 {
			return match
		}
		color, ok := roles[sub[1]]
		if !ok {
			return match
		}
		block := replacePrefixedHex(match, cssColorHexRe, color)
		block = replacePrefixedHex(block, cssStopColorHexRe, color)
		return block
	})

	return accentHexRe.ReplaceAllStringFunc(text, func(match string) string {
		if replacement, ok := accents[strings.ToLower(match)]; ok {
			return replacement
		}
		return match
	})
}

func readSvgText(path string) (string, error) {
	if filepath.Ext(path) == ".svgz" {
		file, err := os.Open(path)
		if err != nil {
			return "", err
		}
		defer file.Close()
		reader, err := gzip.NewReader(file)
		if err != nil {
			return "", err
		}
		defer reader.Close()
		data, err := io.ReadAll(reader)
		if err != nil {
			return "", err
		}
		return string(data), nil
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return "", err
	}
	return string(data), nil
}

func writeSvgText(path, text string) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	mode := os.FileMode(0o644)
	if info, err := os.Stat(path); err == nil {
		mode = info.Mode().Perm()
	}
	tmp, err := os.CreateTemp(dir, "."+filepath.Base(path)+".*.tmp")
	if err != nil {
		return err
	}
	tmpName := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = tmp.Close()
			_ = os.Remove(tmpName)
		}
	}()
	if filepath.Ext(path) == ".svgz" {
		writer := gzip.NewWriter(tmp)
		writer.Header.ModTime = time.Unix(0, 0).UTC()
		if _, err := writer.Write([]byte(text)); err != nil {
			_ = writer.Close()
			return err
		}
		if err := writer.Close(); err != nil {
			return err
		}
	} else {
		if _, err := tmp.WriteString(text); err != nil {
			return err
		}
	}
	if err := tmp.Sync(); err != nil {
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Chmod(tmpName, mode); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func recolorSvgTree(root string, palette map[string]string) error {
	var paths []string
	err := filepath.WalkDir(root, func(path string, d os.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		if d.IsDir() {
			return nil
		}
		info, err := os.Stat(path)
		if err != nil || info.IsDir() {
			return nil
		}
		ext := filepath.Ext(path)
		if ext == ".svg" || ext == ".svgz" {
			paths = append(paths, path)
		}
		return nil
	})
	if err != nil {
		return err
	}
	sort.Strings(paths)
	for _, path := range paths {
		text, err := readSvgText(path)
		if err != nil {
			return err
		}
		if err := writeSvgText(path, recolorSvgText(text, palette)); err != nil {
			return err
		}
	}
	return nil
}

func replaceDirectory(tempTarget, target string) error {
	if info, err := os.Lstat(target); err == nil {
		if info.IsDir() {
			if err := os.RemoveAll(target); err != nil {
				return err
			}
		} else {
			if err := os.Remove(target); err != nil {
				return err
			}
		}
	}
	return os.Rename(tempTarget, target)
}

type pluginAuthor struct {
	Name  string `json:"Name"`
	Email string `json:"Email,omitempty"`
}

type desktopPlugin struct {
	Authors          []pluginAuthor `json:"Authors"`
	Category         string         `json:"Category"`
	Description      string         `json:"Description"`
	EnabledByDefault bool           `json:"EnabledByDefault"`
	ID               string         `json:"Id"`
	License          string         `json:"License"`
	Name             string         `json:"Name"`
	Version          string         `json:"Version"`
	Website          string         `json:"Website"`
}

type desktopMetadata struct {
	KPackageStructure string        `json:"KPackageStructure"`
	KPlugin           desktopPlugin `json:"KPlugin"`
	XPlasmaAPI        string        `json:"X-Plasma-API"`
}

type auroraePlugin struct {
	Authors          []pluginAuthor `json:"Authors"`
	Category         string         `json:"Category"`
	Description      string         `json:"Description"`
	EnabledByDefault bool           `json:"EnabledByDefault"`
	ID               string         `json:"Id"`
	License          string         `json:"License"`
	Name             string         `json:"Name"`
	ServiceTypes     []string       `json:"ServiceTypes"`
	Version          string         `json:"Version"`
	Blur             bool           `json:"X-KDE-PluginInfo-blur"`
}

type auroraeMetadata struct {
	KPackageStructure string        `json:"KPackageStructure"`
	KPlugin           auroraePlugin `json:"KPlugin"`
}

func marshalIndent4(value any) (string, error) {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	encoder.SetIndent("", "    ")
	if err := encoder.Encode(value); err != nil {
		return "", err
	}
	return buffer.String(), nil
}

func renderDesktopThemeMetadata(themeID, displayName, description string) (string, string, string, error) {
	metadataJSON, err := marshalIndent4(desktopMetadata{
		KPackageStructure: "Plasma/Theme",
		KPlugin: desktopPlugin{
			Authors: []pluginAuthor{
				{Name: "Caparazón Shell"},
				{Name: "Vinceliuice", Email: "vinceliuice@hotmail.com"},
			},
			Category:         "Plasma Theme",
			Description:      description,
			EnabledByDefault: true,
			ID:               themeID,
			License:          "GPL-3.0-or-later",
			Name:             displayName,
			Version:          "1.0.0",
			Website:          "https://github.com/leriart/caparazon-shell",
		},
		XPlasmaAPI: "5.0",
	})
	if err != nil {
		return "", "", "", err
	}
	metadataDesktop := "[Desktop Entry]\n" +
		"Name=" + displayName + "\n" +
		"Comment=" + description + "\n" +
		"X-KDE-PluginInfo-Author=Caparazón Shell; Vinceliuice\n" +
		"X-KDE-PluginInfo-Email=vinceliuice@hotmail.com\n" +
		"X-KDE-PluginInfo-Name=" + themeID + "\n" +
		"X-KDE-PluginInfo-Version=1.0.0\n" +
		"X-KDE-PluginInfo-Category=Plasma Theme\n" +
		"X-KDE-PluginInfo-Depends=\n" +
		"X-KDE-PluginInfo-License=GPL-3.0-or-later\n" +
		"X-KDE-PluginInfo-EnabledByDefault=true\n" +
		"X-Plasma-API=5.0\n" +
		"\n" +
		"[ContrastEffect]\n" +
		"enabled=false\n" +
		"contrast=0.2\n" +
		"intensity=1.4\n" +
		"saturation=10\n" +
		"\n" +
		"[AdaptiveTransparency]\n" +
		"enabled=false\n"
	plasmarc := "[AdaptiveTransparency]\n" +
		"enabled=false\n" +
		"\n" +
		"[ContrastEffect]\n" +
		"enabled=false\n"
	return metadataJSON, metadataDesktop, plasmarc, nil
}

func buildDesktopTheme(dest string, themeID, displayName, schemeName, description string, palette map[string]string, light *bool) error {
	colloid := filepath.Join(colloidSourceDir(), "plasma", "desktoptheme")
	darkSource := filepath.Join(colloid, "Colloid-dark")
	lightSource := filepath.Join(colloid, "Colloid-light")
	iconsSource := filepath.Join(colloid, "icons")
	for _, required := range []string{darkSource, lightSource, iconsSource} {
		if !dirExists(required) {
			return newKdeThemeError("no existe el recurso de Colloid: %s", required)
		}
	}

	effectiveLight := paletteIsLight(palette)
	if light != nil {
		effectiveLight = *light
	}
	parent := filepath.Dir(dest)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	tempTarget := filepath.Join(parent, "."+filepath.Base(dest)+".tmp-"+itoa(os.Getpid()))
	if pathExists(tempTarget) {
		if err := os.RemoveAll(tempTarget); err != nil {
			return err
		}
	}
	success := false
	defer func() {
		if !success && pathExists(tempTarget) {
			_ = os.RemoveAll(tempTarget)
		}
	}()
	if err := copyTree(darkSource, tempTarget, false); err != nil {
		return err
	}
	if effectiveLight {
		if err := copyTree(lightSource, tempTarget, true); err != nil {
			return err
		}
	}
	if err := copyTree(iconsSource, filepath.Join(tempTarget, "icons"), true); err != nil {
		return err
	}
	for _, sub := range []string{"widgets", "dialogs"} {
		solid := filepath.Join(tempTarget, "solid", sub)
		if !dirExists(solid) {
			continue
		}
		entries, err := os.ReadDir(solid)
		if err != nil {
			return err
		}
		for _, entry := range entries {
			sourcePath := filepath.Join(solid, entry.Name())
			info, err := os.Stat(sourcePath)
			if err != nil {
				return err
			}
			if info.IsDir() {
				continue
			}
			targetPath := filepath.Join(tempTarget, sub, entry.Name())
			if err := copyFile(sourcePath, targetPath, info.Mode().Perm()); err != nil {
				return err
			}
		}
	}
	for _, removed := range []string{"solid", "translucent"} {
		folder := filepath.Join(tempTarget, removed)
		if dirExists(folder) {
			if err := os.RemoveAll(folder); err != nil {
				return err
			}
		}
	}
	if err := recolorSvgTree(tempTarget, palette); err != nil {
		return err
	}

	metadataJSON, metadataDesktop, plasmarc, err := renderDesktopThemeMetadata(themeID, displayName, description)
	if err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, "metadata.json"), metadataJSON, nil); err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, "metadata.desktop"), metadataDesktop, nil); err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, "plasmarc"), plasmarc, nil); err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, "colors"), renderColorScheme(palette, schemeName, displayName), nil); err != nil {
		return err
	}
	if err := replaceDirectory(tempTarget, dest); err != nil {
		return err
	}
	success = true
	return nil
}

func renderAuroraeRc(template string, palette map[string]string) string {
	p := normalizePaletteMap(palette)
	replacements := []kv{
		{"ActiveTextColor", rgbXML(p["fgSurface"])},
		{"InactiveTextColor", rgbXML(p["fgSurfaceVariant"])},
		{"ActiveFocusedTabColor", rgbXML(p["surfaceContainerHigh"])},
		{"ActiveUnfocusedTabColor", rgbXML(p["surfaceContainer"])},
		{"InactiveFocusedTabColor", rgbXML(p["surfaceContainer"])},
		{"InactiveUnfocusedTabColor", rgbXML(p["surfaceContainer"])},
	}
	for _, replacement := range replacements {
		pattern := regexp.MustCompile(`(?m)^` + regexp.QuoteMeta(replacement.Key) + `=.*$`)
		line := replacement.Key + "=" + replacement.Value
		template = pattern.ReplaceAllStringFunc(template, func(string) string { return line })
	}
	return template
}

func renderAuroraeMetadata(themeID, displayName, description string) (string, string, error) {
	metadataJSON, err := marshalIndent4(auroraeMetadata{
		KPackageStructure: "KWin/Aurorae",
		KPlugin: auroraePlugin{
			Authors: []pluginAuthor{
				{Name: "Caparazón Shell"},
				{Name: "Vinceliuice", Email: "vinceliuice@hotmail.com"},
			},
			Category:         "Plasma 6 Window Decorations",
			Description:      description,
			EnabledByDefault: true,
			ID:               themeID,
			License:          "GPL-3.0-or-later",
			Name:             displayName,
			ServiceTypes:     []string{"KWin/Aurorae"},
			Version:          "1.0.0",
			Blur:             false,
		},
	})
	if err != nil {
		return "", "", err
	}
	metadataDesktop := "[Desktop Entry]\n" +
		"Name=" + displayName + "\n" +
		"Comment=" + description + "\n" +
		"X-KDE-PluginInfo-Author=Caparazón Shell; Vinceliuice\n" +
		"X-KDE-PluginInfo-Email=vinceliuice@hotmail.com\n" +
		"X-KDE-PluginInfo-Name=" + themeID + "\n" +
		"X-KDE-PluginInfo-Version=1.0.0\n" +
		"X-KDE-PluginInfo-Category=Plasma 6 Window Decorations\n" +
		"X-KDE-PluginInfo-Depends=\n" +
		"X-KDE-PluginInfo-License=GPL-3.0-or-later\n" +
		"X-KDE-PluginInfo-EnabledByDefault=true\n" +
		"X-KDE-PluginInfo-blur=false\n"
	return metadataJSON, metadataDesktop, nil
}

func buildAuroraeTheme(dest, themeID, displayName, description string, palette map[string]string, light *bool) error {
	colloid := filepath.Join(colloidSourceDir(), "aurorae")
	darkSource := filepath.Join(colloid, "Colloid-dark-round")
	lightSource := filepath.Join(colloid, "Colloid-light-round")
	commonSource := filepath.Join(colloid, "common")
	for _, required := range []string{darkSource, lightSource, commonSource} {
		if !dirExists(required) {
			return newKdeThemeError("no existe el recurso Aurorae de Colloid: %s", required)
		}
	}

	effectiveLight := paletteIsLight(palette)
	if light != nil {
		effectiveLight = *light
	}
	source := darkSource
	if effectiveLight {
		source = lightSource
	}
	parent := filepath.Dir(dest)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	tempTarget := filepath.Join(parent, "."+filepath.Base(dest)+".tmp-"+itoa(os.Getpid()))
	if pathExists(tempTarget) {
		if err := os.RemoveAll(tempTarget); err != nil {
			return err
		}
	}
	success := false
	defer func() {
		if !success && pathExists(tempTarget) {
			_ = os.RemoveAll(tempTarget)
		}
	}()
	if err := copyTree(source, tempTarget, false); err != nil {
		return err
	}
	commonEntries, err := os.ReadDir(commonSource)
	if err != nil {
		return err
	}
	for _, entry := range commonEntries {
		sourcePath := filepath.Join(commonSource, entry.Name())
		info, err := os.Stat(sourcePath)
		if err != nil {
			return err
		}
		if info.IsDir() {
			continue
		}
		if err := copyFile(sourcePath, filepath.Join(tempTarget, entry.Name()), info.Mode().Perm()); err != nil {
			return err
		}
	}
	rcTemplate := ""
	entries, err := os.ReadDir(tempTarget)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		name := entry.Name()
		candidate := filepath.Join(tempTarget, name)
		info, err := os.Stat(candidate)
		if err != nil {
			return err
		}
		if info.IsDir() || !strings.HasSuffix(name, "rc") || name == "metadata.desktop" {
			continue
		}
		data, err := os.ReadFile(candidate)
		if err != nil {
			return err
		}
		rcTemplate = string(data)
		if err := os.Remove(candidate); err != nil {
			return err
		}
	}
	if rcTemplate == "" {
		return newKdeThemeError("la plantilla Aurorae de Colloid no tiene rc")
	}
	for _, name := range []string{"metadata.desktop", "metadata.json"} {
		target := filepath.Join(tempTarget, name)
		if pathExists(target) {
			if err := os.Remove(target); err != nil {
				return err
			}
		}
	}
	if err := recolorSvgTree(tempTarget, palette); err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, themeID+"rc"), renderAuroraeRc(rcTemplate, palette), nil); err != nil {
		return err
	}
	metadataJSON, metadataDesktop, err := renderAuroraeMetadata(themeID, displayName, description)
	if err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, "metadata.json"), metadataJSON, nil); err != nil {
		return err
	}
	if err := writeAtomicText(filepath.Join(tempTarget, "metadata.desktop"), metadataDesktop, nil); err != nil {
		return err
	}
	if err := replaceDirectory(tempTarget, dest); err != nil {
		return err
	}
	success = true
	return nil
}

func installAssets(dataHome string, env map[string]string) error {
	source := sourceDir()
	lfSource := filepath.Join(source, "look-and-feel")
	if !dirExists(lfSource) {
		return newKdeThemeError("no existe el recurso del tema: %s", lfSource)
	}
	if !dirExists(colloidSourceDir()) {
		return newKdeThemeError("no existe el origen de Colloid en %s", colloidSourceDir())
	}
	pluginSource := wallpaperPluginSourceDir()
	if !dirExists(pluginSource) {
		return newKdeThemeError("no existe el plugin de fondos de Caparazón: %s", pluginSource)
	}

	activePalette, _, err := resolveActivePalette(env, "", "", "", "caparazon")
	if err != nil {
		return err
	}
	for _, variant := range variantOrder {
		info := variants[variant]
		lfID := info.LookAndFeel
		if err := installTree(filepath.Join(lfSource, lfID), lookAndFeelPath(dataHome, variant)); err != nil {
			return err
		}
		choices := detectChoices(variant, env)
		if err := writeAtomicText(filepath.Join(lookAndFeelPath(dataHome, variant), "contents", "defaults"), renderLookAndFeelDefaults(variant, choices), nil); err != nil {
			return err
		}
		palette := info.Palette
		if variant == "caparazon" {
			palette = activePalette
		}
		lightValue := variantIsLight(variant, palette)
		light := &lightValue
		if err := buildDesktopTheme(desktopThemePath(dataHome, info.PlasmaTheme), info.PlasmaTheme, info.Display, info.Scheme, info.Description, palette, light); err != nil {
			return err
		}
		description := "Decoración de ventanas " + info.Display +
			" para Plasma 6 (base Aurorae Colloid, GPL-3.0), esquinas redondeadas y botones lineales."
		if err := buildAuroraeTheme(auroraePath(dataHome, info.Decoration), info.Decoration, info.Display, description, palette, light); err != nil {
			return err
		}
		schemePath := installedSchemePath(dataHome, info.Scheme)
		if err := writeAtomicText(schemePath, renderColorScheme(palette, info.Scheme, info.Display), nil); err != nil {
			return err
		}
	}
	if err := installTree(pluginSource, wallpaperPluginPath(dataHome)); err != nil {
		return err
	}
	return nil
}

func syncColorScheme(dataHome string, palette map[string]string) ([]string, error) {
	written := make([]string, 0, 3)
	schemePath := installedSchemePath(dataHome, "Caparazón")
	if err := writeAtomicText(schemePath, renderColorScheme(palette, "Caparazón", "Caparazón"), nil); err != nil {
		return written, err
	}
	written = append(written, schemePath)

	lightValue := variantIsLight("caparazon", palette)
	light := &lightValue
	theme := desktopThemePath(dataHome, "caparazon")
	if dirExists(theme) {
		if err := buildDesktopTheme(theme, "caparazon", "Caparazón", "Caparazón", variants["caparazon"].Description, palette, light); err != nil {
			return written, err
		}
		written = append(written, filepath.Join(theme, "colors"))
	}
	decoration := auroraePath(dataHome, "Caparazón")
	if dirExists(decoration) {
		description := "Decoración de ventanas Caparazón para Plasma 6 (base Aurorae Colloid, GPL-3.0), esquinas redondeadas y botones lineales."
		if err := buildAuroraeTheme(decoration, "Caparazón", "Caparazón", description, palette, light); err != nil {
			return written, err
		}
		written = append(written, filepath.Join(decoration, "metadata.json"))
	}
	return written, nil
}

func uninstallAssets(dataHome string) []string {
	removed := make([]string, 0, len(variantOrder)*4+1)
	var targets []string
	for _, variant := range variantOrder {
		info := variants[variant]
		targets = append(targets,
			lookAndFeelPath(dataHome, variant),
			desktopThemePath(dataHome, info.PlasmaTheme),
			auroraePath(dataHome, info.Decoration),
			installedSchemePath(dataHome, info.Scheme),
		)
	}
	targets = append(targets, wallpaperPluginPath(dataHome))
	for _, target := range targets {
		info, err := os.Lstat(target)
		if err != nil {
			continue
		}
		if info.IsDir() {
			if err := os.RemoveAll(target); err == nil {
				removed = append(removed, target)
			}
		} else {
			if err := os.Remove(target); err == nil {
				removed = append(removed, target)
			}
		}
	}
	return removed
}

type lookAndFeelPayload struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	Path string `json:"path"`
}

type colorSchemePayload struct {
	Name        string         `json:"name"`
	DisplayName string         `json:"display_name"`
	Path        string         `json:"path"`
	Source      string         `json:"source"`
	Palette     orderedPalette `json:"palette"`
}

type windowDecorationPayload struct {
	Library string `json:"library"`
	Theme   string `json:"theme"`
	Path    string `json:"path"`
}

type wallpaperPluginPayload struct {
	ID   string `json:"id"`
	Path string `json:"path"`
}

type configPayload struct {
	Variant               string                  `json:"variant"`
	DataHome              string                  `json:"data_home"`
	ConfigHome            string                  `json:"config_home"`
	LookAndFeel           lookAndFeelPayload      `json:"look_and_feel"`
	ColorScheme           colorSchemePayload      `json:"color_scheme"`
	PlasmaTheme           string                  `json:"plasma_theme"`
	PlasmaThemePath       string                  `json:"plasma_theme_path"`
	WindowDecoration      windowDecorationPayload `json:"window_decoration"`
	IconTheme             string                  `json:"icon_theme"`
	CursorTheme           string                  `json:"cursor_theme"`
	SoundTheme            string                  `json:"sound_theme"`
	SplashTheme           string                  `json:"splash_theme"`
	WallpaperPlugin       wallpaperPluginPayload  `json:"wallpaper_plugin"`
	ExternalApplyDisabled bool                    `json:"external_apply_disabled"`
	Kdeglobals            string                  `json:"kdeglobals"`
}

func printConfigPayload(env map[string]string, variant, paletteExplicit, style, paletteSource string) (*configPayload, error) {
	info, ok := variants[variant]
	if !ok {
		return nil, newKdeThemeError("variante desconocida: %s", variant)
	}
	palette, palettePath, err := resolveVariantPalette(env, variant, paletteExplicit, style, paletteSource)
	if err != nil {
		return nil, err
	}
	choices := detectChoices(variant, env)
	dataHome := envDataHome(env)
	configHome := envConfigHome(env)
	source := "base"
	if palettePath != "" {
		source = palettePath
	}
	return &configPayload{
		Variant:    variant,
		DataHome:   dataHome,
		ConfigHome: configHome,
		LookAndFeel: lookAndFeelPayload{
			ID:   info.LookAndFeel,
			Name: info.Display,
			Path: lookAndFeelPath(dataHome, variant),
		},
		ColorScheme: colorSchemePayload{
			Name:        info.Scheme,
			DisplayName: info.Display,
			Path:        installedSchemePath(dataHome, info.Scheme),
			Source:      source,
			Palette:     orderedPalette(palette),
		},
		PlasmaTheme:     info.PlasmaTheme,
		PlasmaThemePath: desktopThemePath(dataHome, info.PlasmaTheme),
		WindowDecoration: windowDecorationPayload{
			Library: decorationLibrary,
			Theme:   decorationKeyPrefix + info.Decoration,
			Path:    auroraePath(dataHome, info.Decoration),
		},
		IconTheme:             choices["icon"],
		CursorTheme:           choices["cursor"],
		SoundTheme:            choices["sound"],
		SplashTheme:           info.LookAndFeel,
		WallpaperPlugin:       wallpaperPluginPayload{ID: wallpaperPluginID, Path: wallpaperPluginPath(dataHome)},
		ExternalApplyDisabled: noExternalCommands(env),
		Kdeglobals:            renderKdeglobals(palette, info.Scheme, info.Display, choices["icon"], choices["sound"]),
	}, nil
}

func applyTheme(dataHome, configHome string, env map[string]string, variant string, palette map[string]string, dryRun bool) ([]string, error) {
	info := variants[variant]
	choices := detectChoices(variant, env)
	installedLF := lookAndFeelPath(dataHome, variant)
	defaultsPath := filepath.Join(installedLF, "contents", "defaults")
	if !pathExists(defaultsPath) {
		return nil, newKdeThemeError("el tema global %s no está instalado en %s; ejecuta antes --install", info.LookAndFeel, dataHome)
	}
	executed := make([]string, 0)
	externalDisabled := dryRun || noExternalCommands(env)
	if !externalDisabled {
		for _, command := range runExternalCommands(variant, choices) {
			executed = append(executed, strings.Join(command, " "))
		}
	}
	written, err := applyConfigFiles(configHome, palette, variant, choices)
	if err != nil {
		return executed, err
	}
	for _, path := range written {
		executed = append(executed, "config:"+path)
	}
	return executed, nil
}

func isKdeThemeError(err error) bool {
	var target *kdeThemeError
	return errors.As(err, &target)
}
