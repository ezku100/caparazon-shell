package main

import (
	"os"
	"path/filepath"
	"regexp"
	"strings"
)

var appThemeRoleMap = map[string]string{
	"surface":                   "surface",
	"surface_container":         "surfaceContainer",
	"surface_container_low":     "surfaceContainerLow",
	"surface_container_high":    "surfaceContainerHigh",
	"surface_container_highest": "surfaceContainerHighest",
	"surface_container_lowest":  "surfaceContainerLowest",
	"on_surface":                "fgSurface",
	"on_surface_variant":        "fgSurfaceVariant",
	"outline":                   "outline",
	"outline_variant":           "outlineVariant",
	"primary":                   "primary",
	"on_primary":                "fgPrimary",
	"secondary":                 "secondary",
	"tertiary":                  "tertiary",
	"error":                     "error",
	"error_container":           "errorContainer",
	"on_error_container":        "fgErrorContainer",
}

type appThemeTemplate struct {
	Name      string
	DestParts []string
}

var appThemeTemplates = []appThemeTemplate{
	{"gtk3-colors.css.tmpl", []string{"gtk-3.0", "colors.css"}},
	{"gtk4-colors.css.tmpl", []string{"gtk-4.0", "colors.css"}},
	{"kvantum.kvconfig.tmpl", []string{"Kvantum", "matugen", "matugen.kvconfig"}},
	{"kvantum.svg.tmpl", []string{"Kvantum", "matugen", "matugen.svg"}},
	{"qt5ct-colors.conf.tmpl", []string{"qt5ct", "colors", "matugen.conf"}},
	{"qt6ct-colors.conf.tmpl", []string{"qt6ct", "colors", "matugen.conf"}},
}

var appThemePlaceholderRe = regexp.MustCompile(`\{\{colors\.([a-z0-9_]+)\.(dark|light)\.hex\}\}`)

func snakeToCamel(value string) string {
	parts := strings.Split(value, "_")
	if len(parts) == 0 {
		return value
	}
	var builder strings.Builder
	builder.WriteString(parts[0])
	for _, part := range parts[1:] {
		if part == "" {
			continue
		}
		builder.WriteString(strings.ToUpper(part[:1]))
		builder.WriteString(part[1:])
	}
	return builder.String()
}

func appThemeColor(role string, palette map[string]string, variant string) string {
	target, ok := appThemeRoleMap[role]
	if !ok {
		target = snakeToCamel(role)
	}
	if color := palette[target]; hexRe.MatchString(color) {
		return strings.ToLower(color)
	}
	info, hasVariant := variants[variant]
	if hasVariant {
		if color := info.Palette[target]; hexRe.MatchString(color) {
			return strings.ToLower(color)
		}
	}
	if color := baseDark[target]; hexRe.MatchString(color) {
		return strings.ToLower(color)
	}
	return palette["fgSurface"]
}

func renderAppThemeTemplate(text string, palette map[string]string, variant string) string {
	return appThemePlaceholderRe.ReplaceAllStringFunc(text, func(match string) string {
		parts := appThemePlaceholderRe.FindStringSubmatch(match)
		if len(parts) < 2 {
			return match
		}
		return appThemeColor(parts[1], palette, variant)
	})
}

func syncAppTheme(configHome string, palette map[string]string, variant string) ([]string, error) {
	configTemplates := filepath.Join(configHome, "caparazon", "app-theme", "templates")
	fallbackTemplates := appThemeFallbackTemplatesDir()
	written := make([]string, 0, len(appThemeTemplates))
	for _, spec := range appThemeTemplates {
		templatePath := filepath.Join(configTemplates, spec.Name)
		info, err := os.Stat(templatePath)
		if err != nil || info.IsDir() {
			templatePath = filepath.Join(fallbackTemplates, spec.Name)
			info, err = os.Stat(templatePath)
			if err != nil || info.IsDir() {
				continue
			}
		}
		data, err := os.ReadFile(templatePath)
		if err != nil {
			return written, err
		}
		rendered := renderAppThemeTemplate(string(data), palette, variant)
		destParts := append([]string{configHome}, spec.DestParts...)
		dest := filepath.Join(destParts...)
		if err := writeAtomicText(dest, rendered, nil); err != nil {
			return written, err
		}
		written = append(written, dest)
	}
	return written, nil
}
