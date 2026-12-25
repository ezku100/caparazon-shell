package main

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"regexp"
	"strconv"
	"strings"
)

const (
	themeName           = "Caparazón"
	plasmaTheme         = "caparazon"
	decorationName      = "Caparazón"
	decorationLibrary   = "org.kde.kwin.aurorae"
	decorationKeyPrefix = "__aurorae__svg__"
	colloidSourceSubdir = "upstream/colloid"
	wallpaperPluginID   = "org.caparazon.shell.wallpaper"
	wallpaperPluginSrc  = "plasma/wallpapers"
	soundFallback       = "ocean"
	cursorFallback      = "breeze_cursors"
	iconFallback        = "breeze"
)

var variantOrder = []string{"caparazon", "light", "perla"}

var paletteKeys = []string{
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

var baseDark = map[string]string{
	"surface":                 "#141218",
	"surfaceContainerLowest":  "#0f0d13",
	"surfaceContainerLow":     "#1d1b20",
	"surfaceContainer":        "#211f26",
	"surfaceContainerHigh":    "#2b2930",
	"surfaceContainerHighest": "#36343b",
	"fgSurface":               "#e6e0e9",
	"fgSurfaceVariant":        "#cac4d0",
	"outline":                 "#938f99",
	"outlineVariant":          "#49454f",
	"primary":                 "#d0bcff",
	"fgPrimary":               "#381e72",
	"secondary":               "#ccc2dc",
	"tertiary":                "#efb8c8",
	"error":                   "#f2b8b5",
	"errorContainer":          "#8c1d18",
	"fgErrorContainer":        "#f9dedc",
}

var baseLight = map[string]string{
	"surface":                 "#fef7ff",
	"surfaceContainerLowest":  "#ffffff",
	"surfaceContainerLow":     "#f7f2fa",
	"surfaceContainer":        "#f3edf7",
	"surfaceContainerHigh":    "#ece6f0",
	"surfaceContainerHighest": "#e6e0e9",
	"fgSurface":               "#1d1b20",
	"fgSurfaceVariant":        "#49454f",
	"outline":                 "#79747e",
	"outlineVariant":          "#cac4d0",
	"primary":                 "#6750a4",
	"fgPrimary":               "#ffffff",
	"secondary":               "#625b71",
	"tertiary":                "#7d5260",
	"error":                   "#b3261e",
	"errorContainer":          "#f9dedc",
	"fgErrorContainer":        "#410e0b",
}

var basePerla = map[string]string{
	"surface":                 "#faf9f6",
	"surfaceContainerLowest":  "#ffffff",
	"surfaceContainerLow":     "#f4f2ed",
	"surfaceContainer":        "#edeae4",
	"surfaceContainerHigh":    "#e5e1da",
	"surfaceContainerHighest": "#dbd6cd",
	"fgSurface":               "#1c1b19",
	"fgSurfaceVariant":        "#56534d",
	"outline":                 "#9b968c",
	"outlineVariant":          "#d6d1c7",
	"primary":                 "#6750a4",
	"fgPrimary":               "#ffffff",
	"secondary":               "#625b71",
	"tertiary":                "#7d5260",
	"error":                   "#b3261e",
	"errorContainer":          "#f9dedc",
	"fgErrorContainer":        "#410e0b",
}

var styleToFile = map[string]string{
	"material":    "colors.json",
	"oled":        "colors-oled.json",
	"perla":       "colors-perla.json",
	"ghost":       "colors-ghost.json",
	"mamba-negra": "colors-mamba-negra.json",
}

var styleKeys = []string{"material", "oled", "perla", "ghost", "mamba-negra"}

type variantInfo struct {
	LookAndFeel    string
	Scheme         string
	Display        string
	PlasmaTheme    string
	Decoration     string
	Description    string
	Palette        map[string]string
	CanonicalIcon  string
	IconCandidates []string
}

var variants = map[string]variantInfo{
	"caparazon": {
		LookAndFeel: "org.caparazon.shell.desktop",
		Scheme:      "Caparazón",
		Display:     "Caparazón",
		PlasmaTheme: "caparazon",
		Decoration:  "Caparazón",
		Description: "Tema global Caparazón: Material 3 oscuro opaco, acento lavanda " +
			"#d0bcff, superficies sólidas y decoración Aurorae redondeada.",
		Palette:       baseDark,
		CanonicalIcon: "Papirus-Dark",
		IconCandidates: []string{
			"Papirus-Dark", "Papirus", "breeze-dark", "breeze", "Adwaita", "hicolor",
		},
	},
	"light": {
		LookAndFeel: "org.caparazon.shell.light.desktop",
		Scheme:      "CaparazónLight",
		Display:     "Caparazón Claro",
		PlasmaTheme: "caparazon-light",
		Decoration:  "CaparazónLight",
		Description: "Variante clara de Caparazón: Material 3 opaco, acento lavanda " +
			"profundo y superficies claras.",
		Palette:       baseLight,
		CanonicalIcon: "Papirus",
		IconCandidates: []string{
			"Papirus", "Papirus-Light", "breeze", "breeze-dark", "Adwaita", "hicolor",
		},
	},
	"perla": {
		LookAndFeel: "org.caparazon.shell.perla.desktop",
		Scheme:      "CaparazónPerla",
		Display:     "Caparazón Perla",
		PlasmaTheme: "caparazon-perla",
		Decoration:  "CaparazónPerla",
		Description: "Variante Perla de Caparazón: papel cálido, tinta oscura y acento " +
			"lavanda profundo, todo opaco.",
		Palette:       basePerla,
		CanonicalIcon: "Papirus",
		IconCandidates: []string{
			"Papirus", "Papirus-Light", "breeze", "breeze-dark", "Adwaita", "hicolor",
		},
	},
}

var soundCandidates = []string{"ocean", "oxygen", "freedesktop", "breeze"}
var cursorCandidates = []string{"breeze_cursors", "Adwaita", "breeze", "WhiteSur-cursors"}

var hexRe = regexp.MustCompile(`^#[0-9a-fA-F]{6}$`)

type kdeThemeError struct {
	Message string
}

func (e *kdeThemeError) Error() string { return e.Message }

func newKdeThemeError(format string, args ...any) error {
	return &kdeThemeError{Message: fmt.Sprintf(format, args...)}
}

func asKdeError(err error) error {
	if err == nil {
		return nil
	}
	if _, ok := err.(*kdeThemeError); ok {
		return err
	}
	return &kdeThemeError{Message: err.Error()}
}

// orderedPalette marshals a palette keeping the canonical key order of the
// original Python implementation.
type orderedPalette map[string]string

func (p orderedPalette) MarshalJSON() ([]byte, error) {
	var b strings.Builder
	b.WriteByte('{')
	for index, key := range paletteKeys {
		if index > 0 {
			b.WriteByte(',')
		}
		encodedKey, _ := json.Marshal(key)
		encodedValue, _ := json.Marshal(p[key])
		b.Write(encodedKey)
		b.WriteByte(':')
		b.Write(encodedValue)
	}
	b.WriteByte('}')
	return []byte(b.String()), nil
}

func normalizeHex(value any, fallback string) (string, error) {
	if text, ok := value.(string); ok {
		trimmed := strings.TrimSpace(text)
		if hexRe.MatchString(trimmed) {
			return strings.ToLower(trimmed), nil
		}
	}
	if fallback != "" {
		return fallback, nil
	}
	return "", newKdeThemeError("color inválido: %v", value)
}

func parseHex(value string) (int, int, int, error) {
	text, err := normalizeHex(value, "")
	if err != nil {
		return 0, 0, 0, err
	}
	r, errR := strconv.ParseUint(text[1:3], 16, 8)
	g, errG := strconv.ParseUint(text[3:5], 16, 8)
	b, errB := strconv.ParseUint(text[5:7], 16, 8)
	if errR != nil || errG != nil || errB != nil {
		return 0, 0, 0, newKdeThemeError("color inválido: %s", value)
	}
	return int(r), int(g), int(b), nil
}

func clampChannel(channel float64) int {
	value := int(math.RoundToEven(channel))
	if value < 0 {
		return 0
	}
	if value > 255 {
		return 255
	}
	return value
}

func rgbToHex(red, green, blue float64) string {
	return fmt.Sprintf("#%02x%02x%02x", clampChannel(red), clampChannel(green), clampChannel(blue))
}

func rgbCSV(hexColor string) string {
	red, green, blue, err := parseHex(hexColor)
	if err != nil {
		red, green, blue = 0, 0, 0
	}
	return fmt.Sprintf("%d,%d,%d", red, green, blue)
}

func rgbXML(hexColor string) string {
	red, green, blue, err := parseHex(hexColor)
	if err != nil {
		red, green, blue = 0, 0, 0
	}
	return fmt.Sprintf("%d,%d,%d", red, green, blue)
}

func mixHex(first, second string, weight float64) string {
	if weight < 0 {
		weight = 0
	}
	if weight > 1 {
		weight = 1
	}
	ar, ag, ab, errA := parseHex(first)
	br, bg, bb, errB := parseHex(second)
	if errA != nil || errB != nil {
		return first
	}
	return rgbToHex(
		float64(ar)*(1.0-weight)+float64(br)*weight,
		float64(ag)*(1.0-weight)+float64(bg)*weight,
		float64(ab)*(1.0-weight)+float64(bb)*weight,
	)
}

func relativeLuminance(hexColor string) float64 {
	red, green, blue, err := parseHex(hexColor)
	if err != nil {
		return 0
	}
	channels := make([]float64, 0, 3)
	for _, value := range []int{red, green, blue} {
		srgb := float64(value) / 255.0
		if srgb <= 0.04045 {
			channels = append(channels, srgb/12.92)
		} else {
			channels = append(channels, math.Pow((srgb+0.055)/1.055, 2.4))
		}
	}
	return 0.2126*channels[0] + 0.7152*channels[1] + 0.0722*channels[2]
}

func contrastRatio(first, second string) float64 {
	lumA := relativeLuminance(first)
	lumB := relativeLuminance(second)
	high := math.Max(lumA, lumB)
	low := math.Min(lumA, lumB)
	return (high + 0.05) / (low + 0.05)
}

func ensureContrast(candidate, background, fallback string, minimum float64) string {
	if contrastRatio(candidate, background) >= minimum {
		return candidate
	}
	if contrastRatio(fallback, background) >= minimum {
		return fallback
	}
	return candidate
}

func normalizePalette(raw map[string]any, fallback map[string]string) map[string]string {
	if fallback == nil {
		fallback = baseDark
	}
	result := make(map[string]string, len(paletteKeys))
	if raw == nil {
		for _, key := range paletteKeys {
			result[key] = fallback[key]
		}
		return result
	}
	for _, key := range paletteKeys {
		fallbackValue := fallback[key]
		if fallbackValue == "" {
			fallbackValue = baseDark[key]
		}
		value, err := normalizeHex(raw[key], fallbackValue)
		if err != nil {
			value = fallbackValue
		}
		result[key] = value
	}
	return result
}

func normalizePaletteMap(palette map[string]string) map[string]string {
	raw := make(map[string]any, len(palette))
	for key, value := range palette {
		raw[key] = value
	}
	return normalizePalette(raw, baseDark)
}

func copyPalette(source map[string]string) map[string]string {
	result := make(map[string]string, len(source))
	for key, value := range source {
		result[key] = value
	}
	return result
}

func loadPaletteFile(path string, fallback map[string]string) (map[string]string, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, newKdeThemeError("no se puede leer la paleta %s: %v", path, err)
	}
	var raw any
	if err := json.Unmarshal(data, &raw); err != nil {
		return nil, newKdeThemeError("paleta JSON inválida en %s: %v", path, err)
	}
	object, ok := raw.(map[string]any)
	if !ok {
		return nil, newKdeThemeError("la paleta %s no es un objeto JSON", path)
	}
	return normalizePalette(object, fallback), nil
}

func styleToFilename(style, paletteSource string) string {
	if paletteSource == "wallpaper" {
		return fmt.Sprintf("colors-wallpaper-%s.json", style)
	}
	return styleToFile[style]
}

func resolveActivePalette(env map[string]string, explicit, style, paletteSource, variant string) (map[string]string, string, error) {
	if explicit != "" {
		path := expandUser(explicit)
		info, err := os.Stat(path)
		if err != nil || info.IsDir() {
			return nil, "", newKdeThemeError("no existe la paleta indicada: %s", path)
		}
		palette, err := loadPaletteFile(path, nil)
		return palette, path, err
	}

	info, ok := variants[variant]
	if !ok {
		info = variants["caparazon"]
	}
	fallback := info.Palette

	styleJSON := map[string]any{}
	candidatesStyle := []string{
		joinPath(envConfigHome(env), "caparazon", "style.json"),
		joinPath(envHome(env), ".config", "caparazon", "style.json"),
	}
	for _, stylePath := range candidatesStyle {
		stat, err := os.Stat(stylePath)
		if err != nil || stat.IsDir() {
			continue
		}
		data, err := os.ReadFile(stylePath)
		if err != nil {
			continue
		}
		var decoded any
		if err := json.Unmarshal(data, &decoded); err != nil {
			continue
		}
		if object, ok := decoded.(map[string]any); ok {
			styleJSON = object
			break
		}
	}

	currentStyle := "material"
	if value, ok := styleJSON["style"].(string); ok && value != "" {
		currentStyle = value
	}
	currentSource := "accent"
	if value, ok := styleJSON["paletteSource"].(string); ok && value != "" {
		currentSource = value
	}
	if style != "" {
		currentStyle = style
	}
	if paletteSource != "" {
		currentSource = paletteSource
	}
	if _, ok := styleToFile[currentStyle]; !ok {
		currentStyle = "material"
	}
	if currentSource != "accent" && currentSource != "wallpaper" {
		currentSource = "accent"
	}

	filename := styleToFilename(currentStyle, currentSource)
	var cacheRoots []string
	for _, root := range envCacheHomes(env) {
		cacheRoots = append(cacheRoots, joinPath(root, "caparazon"))
	}
	filenames := []string{filename}
	if filename != "colors.json" {
		filenames = append(filenames, "colors.json")
	}
	if currentStyle != "material" {
		filenames = append(filenames, "colors-wallpaper-material.json")
	}
	for _, cache := range cacheRoots {
		for _, name := range filenames {
			path := joinPath(cache, name)
			stat, err := os.Stat(path)
			if err != nil || stat.IsDir() {
				continue
			}
			palette, err := loadPaletteFile(path, fallback)
			if err != nil {
				continue
			}
			return palette, path, nil
		}
	}
	return copyPalette(fallback), "", nil
}

func resolveVariantPalette(env map[string]string, variant, explicit, style, paletteSource string) (map[string]string, string, error) {
	if variant == "caparazon" {
		return resolveActivePalette(env, explicit, style, paletteSource, "caparazon")
	}
	info, ok := variants[variant]
	if !ok {
		return nil, "", newKdeThemeError("variante desconocida: %s", variant)
	}
	return copyPalette(info.Palette), "", nil
}

type kv struct {
	Key   string
	Value string
}

type kconfigSection struct {
	Name   string
	Values []kv
}

type kconfigDoc struct {
	Sections []kconfigSection
}

func (d *kconfigDoc) section(name string) *kconfigSection {
	for index := range d.Sections {
		if d.Sections[index].Name == name {
			return &d.Sections[index]
		}
	}
	return nil
}

func (d *kconfigDoc) addSection(name string) *kconfigSection {
	d.Sections = append(d.Sections, kconfigSection{Name: name})
	return &d.Sections[len(d.Sections)-1]
}

func (d *kconfigDoc) ensureSection(name string) *kconfigSection {
	if existing := d.section(name); existing != nil {
		return existing
	}
	return d.addSection(name)
}

func (s *kconfigSection) set(key, value string) {
	for index := range s.Values {
		if s.Values[index].Key == key {
			s.Values[index].Value = value
			return
		}
	}
	s.Values = append(s.Values, kv{Key: key, Value: value})
}

func (s *kconfigSection) clone() *kconfigSection {
	copied := &kconfigSection{Name: s.Name, Values: make([]kv, len(s.Values))}
	copy(copied.Values, s.Values)
	return copied
}

func (d *kconfigDoc) clone() *kconfigDoc {
	copied := &kconfigDoc{Sections: make([]kconfigSection, len(d.Sections))}
	for index, section := range d.Sections {
		copied.Sections[index] = *section.clone()
	}
	return copied
}

func buildColorSections(palette map[string]string, schemeName, displayName string) *kconfigDoc {
	p := normalizePaletteMap(palette)
	doc := &kconfigDoc{}

	normalGroup := func(bg, alt, fgOverride string) *kconfigSection {
		text := fgOverride
		if text == "" {
			text = p["fgSurface"]
		}
		primaryFg := ensureContrast(p["primary"], bg, text, 4.5)
		hoverDecoration := ensureContrast(mixHex(p["primary"], p["fgSurface"], 0.15), bg, text, 4.5)
		section := &kconfigSection{Name: ""}
		add := func(key, value string) {
			section.Values = append(section.Values, kv{Key: key, Value: value})
		}
		add("BackgroundAlternate", rgbCSV(alt))
		add("BackgroundNormal", rgbCSV(bg))
		add("DecorationFocus", rgbCSV(p["primary"]))
		add("DecorationHover", rgbCSV(hoverDecoration))
		add("ForegroundActive", rgbCSV(primaryFg))
		add("ForegroundInactive", rgbCSV(ensureContrast(p["fgSurfaceVariant"], bg, text, 4.5)))
		add("ForegroundLink", rgbCSV(primaryFg))
		add("ForegroundNegative", rgbCSV(ensureContrast(p["error"], bg, text, 4.5)))
		add("ForegroundNeutral", rgbCSV(ensureContrast(p["secondary"], bg, text, 4.5)))
		add("ForegroundNormal", rgbCSV(text))
		add("ForegroundPositive", rgbCSV(ensureContrast(p["tertiary"], bg, text, 4.5)))
		add("ForegroundVisited", rgbCSV(ensureContrast(mixHex(p["primary"], p["tertiary"], 0.35), bg, text, 4.5)))
		return section
	}

	appendNamed := func(name string, section *kconfigSection) {
		section.Name = name
		doc.Sections = append(doc.Sections, *section)
	}

	disabledBase := mixHex(p["surfaceContainer"], p["fgSurface"], 0.18)
	inactiveBase := mixHex(p["surfaceContainer"], p["fgSurface"], 0.38)

	disabled := &kconfigSection{Name: "ColorEffects:Disabled"}
	for _, entry := range []kv{
		{"Color", rgbCSV(disabledBase)},
		{"ColorAmount", "0"},
		{"ColorEffect", "0"},
		{"ContrastAmount", "0.65"},
		{"ContrastEffect", "1"},
		{"IntensityAmount", "0.1"},
		{"IntensityEffect", "2"},
	} {
		disabled.Values = append(disabled.Values, entry)
	}
	doc.Sections = append(doc.Sections, *disabled)

	inactive := &kconfigSection{Name: "ColorEffects:Inactive"}
	for _, entry := range []kv{
		{"ChangeSelectionColor", "false"},
		{"Color", rgbCSV(inactiveBase)},
		{"ColorAmount", "0.025"},
		{"ColorEffect", "2"},
		{"ContrastAmount", "0.1"},
		{"ContrastEffect", "2"},
		{"Enable", "false"},
		{"IntensityAmount", "0"},
		{"IntensityEffect", "0"},
	} {
		inactive.Values = append(inactive.Values, entry)
	}
	doc.Sections = append(doc.Sections, *inactive)

	appendNamed("Colors:Button", normalGroup(p["surfaceContainerHigh"], p["surfaceContainerHighest"], ""))
	appendNamed("Colors:Complementary", normalGroup(p["surfaceContainerLow"], p["surfaceContainerLowest"], ""))
	appendNamed("Colors:Header", normalGroup(p["surfaceContainer"], p["surfaceContainerHigh"], ""))
	appendNamed("Colors:Header][Inactive", normalGroup(p["surfaceContainerLow"], p["surfaceContainer"], p["fgSurfaceVariant"]))

	selectionBg := p["primary"]
	selectionFg := p["fgPrimary"]
	selectionForeground := func(candidate string) string {
		return ensureContrast(candidate, selectionBg, selectionFg, 4.5)
	}
	selection := &kconfigSection{Name: "Colors:Selection"}
	for _, entry := range []kv{
		{"BackgroundAlternate", rgbCSV(mixHex(selectionBg, p["surfaceContainer"], 0.15))},
		{"BackgroundNormal", rgbCSV(selectionBg)},
		{"DecorationFocus", rgbCSV(selectionBg)},
		{"DecorationHover", rgbCSV(mixHex(selectionBg, p["fgSurface"], 0.15))},
		{"ForegroundActive", rgbCSV(selectionForeground(p["primary"]))},
		{"ForegroundInactive", rgbCSV(ensureContrast(mixHex(selectionFg, selectionBg, 0.22), selectionBg, selectionFg, 4.5))},
		{"ForegroundLink", rgbCSV(selectionForeground(p["primary"]))},
		{"ForegroundNegative", rgbCSV(selectionForeground(p["error"]))},
		{"ForegroundNeutral", rgbCSV(selectionForeground(p["secondary"]))},
		{"ForegroundNormal", rgbCSV(selectionFg)},
		{"ForegroundPositive", rgbCSV(selectionForeground(p["tertiary"]))},
		{"ForegroundVisited", rgbCSV(selectionForeground(mixHex(p["primary"], p["tertiary"], 0.35)))},
	} {
		selection.Values = append(selection.Values, entry)
	}
	doc.Sections = append(doc.Sections, *selection)

	appendNamed("Colors:Tooltip", normalGroup(p["surfaceContainerHigh"], p["surfaceContainerHighest"], ""))
	appendNamed("Colors:View", normalGroup(p["surface"], p["surfaceContainerLow"], ""))
	appendNamed("Colors:Window", normalGroup(p["surfaceContainer"], p["surfaceContainerHigh"], ""))

	general := &kconfigSection{Name: "General"}
	general.Values = append(general.Values,
		kv{"ColorScheme", schemeName},
		kv{"Name", displayName},
		kv{"shadeSortColumn", "true"},
	)
	doc.Sections = append(doc.Sections, *general)

	kde := &kconfigSection{Name: "KDE"}
	kde.Values = append(kde.Values,
		kv{"contrast", "4"},
		kv{"frameContrast", "0.2"},
	)
	doc.Sections = append(doc.Sections, *kde)

	wm := &kconfigSection{Name: "WM"}
	for _, entry := range []kv{
		{"activeBackground", rgbCSV(p["surfaceContainerHigh"])},
		{"activeBlend", rgbCSV(p["fgSurface"])},
		{"activeForeground", rgbCSV(p["fgSurface"])},
		{"inactiveBackground", rgbCSV(p["surfaceContainer"])},
		{"inactiveBlend", rgbCSV(p["fgSurfaceVariant"])},
		{"inactiveForeground", rgbCSV(p["fgSurfaceVariant"])},
	} {
		wm.Values = append(wm.Values, entry)
	}
	doc.Sections = append(doc.Sections, *wm)

	return doc
}

func renderKconfig(sections *kconfigDoc) string {
	lines := make([]string, 0, len(sections.Sections)*8)
	for _, section := range sections.Sections {
		lines = append(lines, "["+section.Name+"]")
		for _, entry := range section.Values {
			lines = append(lines, entry.Key+"="+entry.Value)
		}
		lines = append(lines, "")
	}
	joined := strings.Join(lines, "\n")
	joined = strings.TrimRight(joined, "\n")
	return joined + "\n"
}

func renderColorScheme(palette map[string]string, schemeName, displayName string) string {
	return renderKconfig(buildColorSections(palette, schemeName, displayName))
}

func renderKdeglobals(palette map[string]string, schemeName, displayName, iconTheme, soundTheme string) string {
	sections := buildColorSections(palette, schemeName, displayName)
	kde := sections.section("KDE")
	if kde == nil {
		kde = sections.ensureSection("KDE")
	}
	kde.set("widgetStyle", "Breeze")
	icons := &kconfigSection{Name: "Icons", Values: []kv{{Key: "Theme", Value: iconTheme}}}
	sounds := &kconfigSection{Name: "Sounds", Values: []kv{{Key: "Theme", Value: soundTheme}}}
	sections.Sections = append(sections.Sections, *icons, *sounds)
	return renderKconfig(sections)
}
