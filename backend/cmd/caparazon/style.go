package main

import (
	"encoding/json"
	"fmt"
	"os"
	"strings"
)

var stylesList = []string{"material", "oled", "perla", "ghost", "mamba-negra"}
var paletteSources = []string{"accent", "wallpaper"}

var styleDefaults = map[string]any{
	"style":         "material",
	"auto":          false,
	"profile":       "caparazon",
	"paletteSource": "accent",
}

func styleForUpdate() (map[string]any, string, error) {
	path := stylePath()
	info, err := os.Stat(path)
	if err == nil {
		if info.IsDir() {
			return nil, "", fail(fmt.Sprintf("style.json no es un archivo: %s", path), 1)
		}
		data, err := readJSONObject(path, "style.json")
		if err != nil {
			return nil, "", err
		}
		return data, path, nil
	}
	data := map[string]any{}
	for key, value := range styleDefaults {
		data[key] = value
	}
	return data, path, nil
}

func cmdStyle(args []string) error {
	args, noRestart := removeFlag(args, "--no-restart")
	if len(args) == 0 || args[0] == "show" || args[0] == "mostrar" {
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
				fmt.Println("Uso: caparazon style show [--json]")
				return nil
			default:
				return fail(fmt.Sprintf("Opción desconocida para style show: %s", arg), 2)
			}
		}
		path := stylePath()
		exists := fileExists(path)
		data := map[string]any{}
		if exists {
			var err error
			data, err = readJSONObject(path, "style.json")
			if err != nil {
				return err
			}
		} else {
			for key, value := range styleDefaults {
				data[key] = value
			}
		}
		summary := map[string]any{
			"style":         valueOrDefault(data, "style", "material"),
			"auto":          boolOr(data["auto"], false),
			"profile":       valueOrDefault(data, "profile", "caparazon"),
			"paletteSource": valueOrDefault(data, "paletteSource", "accent"),
		}
		if jsonOutput {
			payload := map[string]any{"path": path, "exists": exists}
			for key, value := range summary {
				payload[key] = value
			}
			writeStdoutJSONIndent(payload)
			return nil
		}
		fmt.Printf("Estilo de Caparazón Shell (%s)\n", path)
		if !exists {
			fmt.Println("  (no existe style.json; valores por defecto)")
		}
		fmt.Printf("  style:         %v\n", summary["style"])
		fmt.Printf("  auto:          %v\n", summary["auto"])
		fmt.Printf("  profile:       %v\n", summary["profile"])
		fmt.Printf("  paletteSource: %v\n", summary["paletteSource"])
		return nil
	}
	if args[0] == "list" {
		rest := args[1:]
		jsonOutput := false
		for _, arg := range rest {
			switch arg {
			case "--json":
				jsonOutput = true
			case "-h", "--help":
				fmt.Println("Uso: caparazon style list [--json]")
				return nil
			default:
				return fail(fmt.Sprintf("Opción desconocida para style list: %s", arg), 2)
			}
		}
		profiles := availableProfiles()
		if jsonOutput {
			items := make([]map[string]any, 0, len(profiles))
			for _, profile := range profiles {
				items = append(items, map[string]any{
					"id":          profile.ID,
					"name":        profile.Name,
					"description": profile.Description,
				})
			}
			writeStdoutJSONIndent(map[string]any{"styles": stylesList, "profiles": items})
			return nil
		}
		fmt.Println("Estilos de color:")
		for _, style := range stylesList {
			fmt.Printf("  - %s\n", style)
		}
		fmt.Println("Perfiles visuales:")
		for _, profile := range profiles {
			line := fmt.Sprintf("  - %s", profile.ID)
			if profile.Name != "" && profile.Name != profile.ID {
				line += fmt.Sprintf(" (%s)", profile.Name)
			}
			if profile.Description != "" {
				line += ": " + profile.Description
			}
			fmt.Println(line)
		}
		return nil
	}
	command := strings.ToLower(strings.TrimSpace(args[0]))
	rest := args[1:]
	switch command {
	case "palette", "set":
		if len(rest) != 1 {
			return fail("Uso: caparazon style palette <material|oled|perla|ghost|mamba-negra>", 2)
		}
		value := strings.ToLower(strings.TrimSpace(rest[0]))
		if !containsString(stylesList, value) {
			return fail(fmt.Sprintf("Estilo de color inválido: %q. Disponibles: %s", rest[0], strings.Join(stylesList, ", ")), 2)
		}
		data, path, err := styleForUpdate()
		if err != nil {
			return err
		}
		data["style"] = value
		if err := writeJSONFile(path, data); err != nil {
			return err
		}
		fmt.Printf("Estilo de color actualizado: %s (%s)\n", value, path)
		noteShellRestart(noRestart, false)
		return nil
	case "profile":
		if len(rest) != 1 {
			return fail("Uso: caparazon style profile <id>", 2)
		}
		value, err := validateProfileID(rest[0])
		if err != nil {
			return err
		}
		data, path, err := styleForUpdate()
		if err != nil {
			return err
		}
		data["profile"] = value
		if err := writeJSONFile(path, data); err != nil {
			return err
		}
		fmt.Printf("Perfil visual actualizado: %s (%s)\n", value, path)
		noteShellRestart(noRestart, false)
		return nil
	case "source":
		if len(rest) != 1 {
			return fail("Uso: caparazon style source accent|wallpaper", 2)
		}
		value := strings.ToLower(strings.TrimSpace(rest[0]))
		if !containsString(paletteSources, value) {
			return fail(fmt.Sprintf("Fuente de paleta inválida: %q. Usa accent o wallpaper.", rest[0]), 2)
		}
		data, path, err := styleForUpdate()
		if err != nil {
			return err
		}
		data["paletteSource"] = value
		if err := writeJSONFile(path, data); err != nil {
			return err
		}
		fmt.Printf("Fuente de paleta actualizada: %s (%s)\n", value, path)
		noteShellRestart(noRestart, false)
		return nil
	case "auto":
		if len(rest) != 1 {
			return fail("Uso: caparazon style auto on|off", 2)
		}
		flag, err := parseBoolFlag(rest[0], "style auto")
		if err != nil {
			return err
		}
		data, path, err := styleForUpdate()
		if err != nil {
			return err
		}
		data["auto"] = flag
		if err := writeJSONFile(path, data); err != nil {
			return err
		}
		state := "off"
		if flag {
			state = "on"
		}
		fmt.Printf("Estilo automático: %s (%s)\n", state, path)
		noteShellRestart(noRestart, false)
		return nil
	default:
		return fail(fmt.Sprintf("Subcomando desconocido para style: %q. Usa show, list, palette, profile, source o auto.", args[0]), 2)
	}
}

func valueOrDefault(data map[string]any, key string, fallback any) any {
	if value, ok := data[key]; ok && value != nil {
		return value
	}
	return fallback
}

func writeStdoutJSONIndent(payload any) {
	raw, _ := json.MarshalIndent(payload, "", "  ")
	fmt.Println(string(raw))
}
