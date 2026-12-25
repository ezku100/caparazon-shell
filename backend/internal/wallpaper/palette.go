package wallpaper

import (
	"encoding/json"
	"fmt"
	"math"
	"regexp"
	"sort"
	"strings"
)

var styles = []string{"material", "oled", "perla", "ghost", "mamba-negra"}

// Palette mantiene el orden de PALETTE_KEYS al serializarse.
type Palette struct {
	Surface                 string `json:"surface"`
	SurfaceContainerLowest  string `json:"surfaceContainerLowest"`
	SurfaceContainerLow     string `json:"surfaceContainerLow"`
	SurfaceContainer        string `json:"surfaceContainer"`
	SurfaceContainerHigh    string `json:"surfaceContainerHigh"`
	SurfaceContainerHighest string `json:"surfaceContainerHighest"`
	FgSurface               string `json:"fgSurface"`
	FgSurfaceVariant        string `json:"fgSurfaceVariant"`
	Outline                 string `json:"outline"`
	OutlineVariant          string `json:"outlineVariant"`
	Primary                 string `json:"primary"`
	FgPrimary               string `json:"fgPrimary"`
	Secondary               string `json:"secondary"`
	Tertiary                string `json:"tertiary"`
	Error                   string `json:"error"`
	ErrorContainer          string `json:"errorContainer"`
	FgErrorContainer        string `json:"fgErrorContainer"`
}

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

type paletteMaps map[string]string

var fixedSurfaces = map[string]map[string]string{
	"oled": {
		"surface":                 "#000000",
		"surfaceContainerLowest":  "#000000",
		"surfaceContainerLow":     "#080808",
		"surfaceContainer":        "#0F0F0F",
		"surfaceContainerHigh":    "#161616",
		"surfaceContainerHighest": "#1E1E1E",
		"fgSurface":               "#F2F2F2",
		"fgSurfaceVariant":        "#B8B8B8",
		"outline":                 "#6E6E6E",
		"outlineVariant":          "#2A2A2A",
	},
	"perla": {
		"surface":                 "#FAF9F6",
		"surfaceContainerLowest":  "#FFFFFF",
		"surfaceContainerLow":     "#F4F2ED",
		"surfaceContainer":        "#EDEAE4",
		"surfaceContainerHigh":    "#E5E1DA",
		"surfaceContainerHighest": "#DBD6CD",
		"fgSurface":               "#1C1B19",
		"fgSurfaceVariant":        "#56534D",
		"outline":                 "#9B968C",
		"outlineVariant":          "#D6D1C7",
	},
	"ghost": {
		"surface":                 "#FFFFFF",
		"surfaceContainerLowest":  "#FFFFFF",
		"surfaceContainerLow":     "#F8F7F4",
		"surfaceContainer":        "#F1F0EC",
		"surfaceContainerHigh":    "#EAE8E3",
		"surfaceContainerHighest": "#E2E0DA",
		"fgSurface":               "#1C1B19",
		"fgSurfaceVariant":        "#56534D",
		"outline":                 "#9B968C",
		"outlineVariant":          "#D6D1C7",
	},
	"mamba-negra": {
		"surface":                 "#000000",
		"surfaceContainerLowest":  "#000000",
		"surfaceContainerLow":     "#000000",
		"surfaceContainer":        "#000000",
		"surfaceContainerHigh":    "#161616",
		"surfaceContainerHighest": "#1E1E1E",
		"fgSurface":               "#F2F2F2",
		"fgSurfaceVariant":        "#B8B8B8",
		"outline":                 "#6E6E6E",
		"outlineVariant":          "#2A2A2A",
	},
}

var fallbackMaterialSurfaces = map[string]string{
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
}

var hexPattern = regexp.MustCompile(`^#[0-9a-fA-F]{6}$`)

func normalizeHex(value any) (string, error) {
	text, ok := value.(string)
	if !ok {
		return "", fmt.Errorf("color no textual")
	}
	text = strings.TrimSpace(text)
	if !hexPattern.MatchString(text) {
		return "", fmt.Errorf("color inválido: %v", value)
	}
	return strings.ToLower(text), nil
}

func paletteFromMaps(surfaces map[string]string, accents map[string]string) (Palette, error) {
	values := map[string]string{}
	for _, key := range paletteKeys {
		if value, ok := surfaces[key]; ok {
			values[key] = value
		} else {
			value, ok := accents[key]
			if !ok {
				return Palette{}, fmt.Errorf("falta el color %s", key)
			}
			values[key] = value
		}
	}
	for _, key := range paletteKeys {
		if _, err := normalizeHex(values[key]); err != nil {
			return Palette{}, err
		}
	}
	return Palette{
		Surface:                 values["surface"],
		SurfaceContainerLowest:  values["surfaceContainerLowest"],
		SurfaceContainerLow:     values["surfaceContainerLow"],
		SurfaceContainer:        values["surfaceContainer"],
		SurfaceContainerHigh:    values["surfaceContainerHigh"],
		SurfaceContainerHighest: values["surfaceContainerHighest"],
		FgSurface:               values["fgSurface"],
		FgSurfaceVariant:        values["fgSurfaceVariant"],
		Outline:                 values["outline"],
		OutlineVariant:          values["outlineVariant"],
		Primary:                 values["primary"],
		FgPrimary:               values["fgPrimary"],
		Secondary:               values["secondary"],
		Tertiary:                values["tertiary"],
		Error:                   values["error"],
		ErrorContainer:          values["errorContainer"],
		FgErrorContainer:        values["fgErrorContainer"],
	}, nil
}

func matugenRole(colors map[string]any, role string, mode string) (string, error) {
	node, ok := colors[role]
	if !ok {
		return "", fmt.Errorf("falta el rol %s", role)
	}
	nodeMap, ok := node.(map[string]any)
	if !ok {
		return "", fmt.Errorf("rol inválido: %s", role)
	}
	variant, ok := nodeMap[mode]
	if !ok {
		return "", fmt.Errorf("falta %s.%s", role, mode)
	}
	if text, ok := variant.(string); ok {
		return normalizeHex(text)
	}
	if variantMap, ok := variant.(map[string]any); ok {
		for _, key := range []string{"color", "hex", "value"} {
			if value, ok := variantMap[key]; ok {
				return normalizeHex(value)
			}
		}
	}
	return "", fmt.Errorf("formato inválido en %s.%s", role, mode)
}

func accentsFromMatugen(colors map[string]any, mode string) (map[string]string, error) {
	roles := []struct {
		key  string
		role string
	}{
		{"primary", "primary"},
		{"fgPrimary", "on_primary"},
		{"secondary", "secondary"},
		{"tertiary", "tertiary"},
		{"error", "error"},
		{"errorContainer", "error_container"},
		{"fgErrorContainer", "on_error_container"},
	}
	result := map[string]string{}
	for _, item := range roles {
		value, err := matugenRole(colors, item.role, mode)
		if err != nil {
			return nil, err
		}
		result[item.key] = value
	}
	return result, nil
}

func surfacesMaterialFromMatugen(colors map[string]any) (map[string]string, error) {
	roles := []struct {
		key  string
		role string
	}{
		{"surface", "surface"},
		{"surfaceContainerLowest", "surface_container_lowest"},
		{"surfaceContainerLow", "surface_container_low"},
		{"surfaceContainer", "surface_container"},
		{"surfaceContainerHigh", "surface_container_high"},
		{"surfaceContainerHighest", "surface_container_highest"},
		{"fgSurface", "on_surface"},
		{"fgSurfaceVariant", "on_surface_variant"},
		{"outline", "outline"},
		{"outlineVariant", "outline_variant"},
	}
	result := map[string]string{}
	for _, item := range roles {
		value, err := matugenRole(colors, item.role, "dark")
		if err != nil {
			return nil, err
		}
		result[item.key] = value
	}
	return result, nil
}

func buildPalettesFromMatugen(data any) (map[string]Palette, error) {
	root, ok := data.(map[string]any)
	if !ok {
		return nil, fmt.Errorf("salida de matugen sin objeto raíz")
	}
	colors, ok := root["colors"].(map[string]any)
	if !ok {
		return nil, fmt.Errorf("salida de matugen sin colors")
	}
	dark, err := accentsFromMatugen(colors, "dark")
	if err != nil {
		return nil, err
	}
	light, err := accentsFromMatugen(colors, "light")
	if err != nil {
		return nil, err
	}
	materialSurfaces, err := surfacesMaterialFromMatugen(colors)
	if err != nil {
		return nil, err
	}
	combinations := []struct {
		style    string
		surfaces map[string]string
		accents  map[string]string
	}{
		{"material", materialSurfaces, dark},
		{"oled", fixedSurfaces["oled"], dark},
		{"perla", fixedSurfaces["perla"], light},
		{"ghost", fixedSurfaces["ghost"], dark},
		{"mamba-negra", fixedSurfaces["mamba-negra"], light},
	}
	result := map[string]Palette{}
	for _, item := range combinations {
		palette, err := paletteFromMaps(item.surfaces, item.accents)
		if err != nil {
			return nil, err
		}
		result[item.style] = palette
	}
	return result, nil
}

func clamp(value, low, high float64) float64 {
	return math.Max(low, math.Min(high, value))
}

func hlsHue(m1, m2, hue float64) float64 {
	if hue > 1 {
		hue -= 1
	} else if hue < 0 {
		hue += 1
	}
	if hue*6 < 1 {
		return m1 + (m2-m1)*hue*6
	}
	if hue*2 < 1 {
		return m2
	}
	if hue*3 < 2 {
		return m1 + (m2-m1)*(2.0/3.0-hue)*6
	}
	return m1
}

func hlsToRGB(hue, lightness, saturation float64) (float64, float64, float64) {
	if saturation == 0 {
		return lightness, lightness, lightness
	}
	var m2 float64
	if lightness <= 0.5 {
		m2 = lightness * (1 + saturation)
	} else {
		m2 = lightness + saturation - lightness*saturation
	}
	m1 := 2*lightness - m2
	return hlsHue(m1, m2, hue+1.0/3.0),
		hlsHue(m1, m2, hue),
		hlsHue(m1, m2, hue-1.0/3.0)
}

func hexFromHSL(hue, saturation, lightness float64) string {
	hue = math.Mod(hue, 1)
	if hue < 0 {
		hue += 1
	}
	red, green, blue := hlsToRGB(hue, clamp(lightness, 0, 1), clamp(saturation, 0, 1))
	toByte := func(value float64) int {
		return int(math.RoundToEven(clamp(value, 0, 1) * 255))
	}
	return fmt.Sprintf("#%02x%02x%02x", toByte(red), toByte(green), toByte(blue))
}

func rgbToHSV(red, green, blue float64) (float64, float64, float64) {
	maxc := math.Max(red, math.Max(green, blue))
	minc := math.Min(red, math.Min(green, blue))
	value := maxc
	if maxc == minc {
		return 0, 0, value
	}
	saturation := (maxc - minc) / maxc
	var hue float64
	switch maxc {
	case red:
		hue = (green - blue) / (maxc - minc)
	case green:
		hue = 2.0 + (blue-red)/(maxc-minc)
	default:
		hue = 4.0 + (red-green)/(maxc-minc)
	}
	hue = math.Mod(hue/6.0, 1.0)
	if hue < 0 {
		hue += 1
	}
	return hue, saturation, value
}

func hueDistance(first, second float64) float64 {
	diff := math.Mod(math.Abs(first-second), 1.0)
	return math.Min(diff, 1.0-diff)
}

type colorBucket struct {
	weight float64
	cos    float64
	sin    float64
	sat    float64
}

func accentSeedsFromRGB(rgb []byte) ([6]float64, error) {
	var result [6]float64
	if len(rgb) < 3 {
		return result, fmt.Errorf("se necesitan al menos 3 bytes RGB")
	}
	pixelCount := len(rgb) / 3
	if pixelCount > 4096 {
		pixelCount = 4096
	}
	buckets := map[int]*colorBucket{}
	for index := 0; index < pixelCount; index++ {
		offset := index * 3
		red := float64(rgb[offset]) / 255.0
		green := float64(rgb[offset+1]) / 255.0
		blue := float64(rgb[offset+2]) / 255.0
		hue, saturation, value := rgbToHSV(red, green, blue)
		if saturation < 0.18 || value < 0.15 {
			continue
		}
		bucketIndex := int(hue*12) % 12
		bucket, ok := buckets[bucketIndex]
		if !ok {
			bucket = &colorBucket{}
			buckets[bucketIndex] = bucket
		}
		angle := 2.0 * math.Pi * hue
		weight := saturation * (0.35 + 0.65*value)
		bucket.weight += weight
		bucket.cos += math.Cos(angle) * weight
		bucket.sin += math.Sin(angle) * weight
		bucket.sat += saturation * weight
	}
	if len(buckets) == 0 {
		return [6]float64{0.58, 0.55, 0.64, 0.34, 0.10, 0.50}, nil
	}
	type orderedBucket struct {
		index  int
		bucket *colorBucket
	}
	ordered := make([]orderedBucket, 0, len(buckets))
	for index, bucket := range buckets {
		ordered = append(ordered, orderedBucket{index, bucket})
	}
	sort.Slice(ordered, func(i, j int) bool {
		if ordered[i].bucket.weight != ordered[j].bucket.weight {
			return ordered[i].bucket.weight > ordered[j].bucket.weight
		}
		return ordered[i].index < ordered[j].index
	})
	type candidate struct {
		hue        float64
		saturation float64
	}
	candidates := []candidate{}
	for _, item := range ordered {
		weight := item.bucket.weight
		if weight <= 0 {
			continue
		}
		hue := math.Mod(math.Atan2(item.bucket.sin, item.bucket.cos)/(2.0*math.Pi), 1.0)
		if hue < 0 {
			hue += 1
		}
		saturation := clamp(item.bucket.sat/weight, 0, 1)
		accepted := true
		for _, known := range candidates {
			if hueDistance(hue, known.hue) < 0.08 {
				accepted = false
				break
			}
		}
		if accepted {
			candidates = append(candidates, candidate{hue, saturation})
		}
	}
	if len(candidates) == 0 {
		return [6]float64{0.58, 0.55, 0.64, 0.34, 0.10, 0.50}, nil
	}
	primaryH, primaryS := candidates[0].hue, candidates[0].saturation
	secondaryH, secondaryS := primaryH, primaryS
	if len(candidates) >= 2 {
		secondaryH, secondaryS = candidates[1].hue, candidates[1].saturation
	}
	tertiaryH, tertiaryS := math.Mod(primaryH+1.0/6.0, 1.0), primaryS
	if len(candidates) >= 3 {
		tertiaryH, tertiaryS = candidates[2].hue, candidates[2].saturation
	}
	result = [6]float64{primaryH, primaryS, secondaryH, secondaryS, tertiaryH, tertiaryS}
	return result, nil
}

func fallbackAccentsFromRGB(rgb []byte) (map[string]string, map[string]string, error) {
	seeds, err := accentSeedsFromRGB(rgb)
	if err != nil {
		return nil, nil, err
	}
	primaryH, primaryS := seeds[0], seeds[1]
	secondaryH, secondaryS := seeds[2], seeds[3]
	tertiaryH, tertiaryS := seeds[4], seeds[5]
	dark := map[string]string{
		"primary":          hexFromHSL(primaryH, clamp(0.45+0.40*primaryS, 0.45, 0.82), 0.72),
		"fgPrimary":        hexFromHSL(primaryH, clamp(0.35+0.35*primaryS, 0.35, 0.70), 0.18),
		"secondary":        hexFromHSL(secondaryH, clamp(0.20+0.30*secondaryS, 0.20, 0.50), 0.74),
		"tertiary":         hexFromHSL(tertiaryH, clamp(0.40+0.35*tertiaryS, 0.40, 0.78), 0.76),
		"error":            hexFromHSL(0.01, 0.78, 0.78),
		"errorContainer":   hexFromHSL(0.01, 0.72, 0.25),
		"fgErrorContainer": hexFromHSL(0.01, 0.82, 0.88),
	}
	light := map[string]string{
		"primary":          hexFromHSL(primaryH, clamp(0.55+0.35*primaryS, 0.55, 0.90), 0.38),
		"fgPrimary":        hexFromHSL(primaryH, 0.25, 0.97),
		"secondary":        hexFromHSL(secondaryH, clamp(0.25+0.30*secondaryS, 0.25, 0.55), 0.42),
		"tertiary":         hexFromHSL(tertiaryH, clamp(0.45+0.30*tertiaryS, 0.45, 0.78), 0.40),
		"error":            hexFromHSL(0.01, 0.75, 0.42),
		"errorContainer":   hexFromHSL(0.01, 0.80, 0.86),
		"fgErrorContainer": hexFromHSL(0.01, 0.70, 0.22),
	}
	return dark, light, nil
}

func buildFallbackPalettes(rgb []byte) (map[string]Palette, error) {
	dark, light, err := fallbackAccentsFromRGB(rgb)
	if err != nil {
		return nil, err
	}
	combinations := []struct {
		style    string
		surfaces map[string]string
		accents  map[string]string
	}{
		{"material", fallbackMaterialSurfaces, dark},
		{"oled", fixedSurfaces["oled"], dark},
		{"perla", fixedSurfaces["perla"], light},
		{"ghost", fixedSurfaces["ghost"], dark},
		{"mamba-negra", fixedSurfaces["mamba-negra"], light},
	}
	result := map[string]Palette{}
	for _, item := range combinations {
		palette, err := paletteFromMaps(item.surfaces, item.accents)
		if err != nil {
			return nil, err
		}
		result[item.style] = palette
	}
	return result, nil
}

func parseMatugenOutput(stdout string) any {
	var parsed any
	if err := json.Unmarshal([]byte(stdout), &parsed); err == nil {
		return parsed
	}
	start := strings.Index(stdout, "{")
	end := strings.LastIndex(stdout, "}")
	if start >= 0 && end > start {
		if err := json.Unmarshal([]byte(stdout[start:end+1]), &parsed); err == nil {
			return parsed
		}
	}
	return nil
}
