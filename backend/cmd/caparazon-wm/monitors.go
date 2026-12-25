package main

import (
	"encoding/json"
	"fmt"
	"os"
	"strconv"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

func kscreenOutputs() ([]map[string]any, bool) {
	kscreen := kdeutil.Which("kscreen-doctor")
	if kscreen == "" {
		return nil, false
	}
	res := kdeutil.Run(kscreen, "--json", "-o")
	raw := res.Stdout
	start := strings.Index(raw, "{")
	end := strings.LastIndex(raw, "}")
	if start < 0 || end <= start {
		return nil, false
	}
	var doc map[string]any
	if json.Unmarshal([]byte(raw[start:end+1]), &doc) != nil {
		return nil, false
	}
	rows, ok := doc["outputs"].([]any)
	if !ok {
		return nil, false
	}
	outputs := make([]map[string]any, 0, len(rows))
	for _, row := range rows {
		if entry, ok := row.(map[string]any); ok {
			outputs = append(outputs, entry)
		}
	}
	return outputs, true
}

func normalizeTransform(value string) string {
	text := strings.ToLower(strings.ReplaceAll(strings.ReplaceAll(strings.TrimSpace(value), " ", ""), "_", "-"))
	switch text {
	case "90", "left":
		return "90"
	case "180", "inverted":
		return "180"
	case "270", "right":
		return "270"
	case "flipped-90":
		return "flipped-90"
	case "flipped-180":
		return "flipped-180"
	case "flipped-270":
		return "flipped-270"
	default:
		return "normal"
	}
}

func kscreenRotation(value string) string {
	switch normalizeTransform(value) {
	case "90":
		return "left"
	case "180":
		return "inverted"
	case "270":
		return "right"
	default:
		return "normal"
	}
}

func modeLabelFromMap(mode map[string]any) string {
	if label, ok := mode["label"].(string); ok && label != "" {
		return label
	}
	width := intValue(mode["width"])
	height := intValue(mode["height"])
	if width == 0 || height == 0 {
		return ""
	}
	refresh := floatValue(mode["refreshRate"])
	if refresh == 0 {
		refresh = floatValue(mode["refresh"]) / 1000
	}
	if refresh > 0 {
		return fmt.Sprintf("%dx%d@%.3f", width, height, refresh)
	}
	return fmt.Sprintf("%dx%d", width, height)
}

func montageModes(output map[string]any) []map[string]any {
	modes := []map[string]any{}
	if raw, ok := output["modes"].([]any); ok {
		for _, item := range raw {
			switch typed := item.(type) {
			case map[string]any:
				label := modeLabelFromMap(typed)
				if label != "" {
					modes = append(modes, map[string]any{"label": label})
				}
			case string:
				if typed != "" {
					modes = append(modes, map[string]any{"label": typed})
				}
			}
		}
	}
	if len(modes) == 0 {
		if label := modeLabelFromMap(output); label != "" {
			modes = append(modes, map[string]any{"label": label})
		}
	}
	return modes
}

func outputCurrentMode(output map[string]any) string {
	if mode, ok := output["mode"].(string); ok && mode != "" {
		return mode
	}
	if mode, ok := output["currentMode"].(string); ok && mode != "" {
		return mode
	}
	return modeLabelFromMap(output)
}

func monitorState() map[string]any {
	rows, ok := kscreenOutputs()
	if !ok {
		return map[string]any{
			"outputs":    []any{},
			"configured": false,
			"error":      "kscreen-doctor no está disponible",
		}
	}
	primaryName := ""
	bestPriority := 0.0
	for _, row := range rows {
		name, _ := row["name"].(string)
		if name == "" {
			continue
		}
		if enabled, ok := row["enabled"].(bool); ok && !enabled {
			continue
		}
		if connected, ok := row["connected"].(bool); ok && !connected {
			continue
		}
		if priority, ok := row["priority"].(float64); ok && priority > 0 {
			if primaryName == "" || priority < bestPriority {
				primaryName = name
				bestPriority = priority
			}
		}
	}
	if primaryName == "" {
		for _, row := range rows {
			name, _ := row["name"].(string)
			if name != "" {
				primaryName = name
				break
			}
		}
	}
	outputs := make([]any, 0, len(rows))
	for _, row := range rows {
		name, _ := row["name"].(string)
		if name == "" {
			continue
		}
		enabled := true
		if value, ok := row["enabled"].(bool); ok {
			enabled = value
		}
		connected := true
		if value, ok := row["connected"].(bool); ok {
			connected = value
		}
		x := intValue(row["x"])
		y := intValue(row["y"])
		if pos, ok := row["pos"].(map[string]any); ok {
			x = intValue(pos["x"])
			y = intValue(pos["y"])
		}
		if position, ok := row["position"].(map[string]any); ok {
			x = intValue(position["x"])
			y = intValue(position["y"])
		}
		transform := "normal"
		if value, ok := row["transform"].(string); ok {
			transform = normalizeTransform(value)
		} else if value, ok := row["rotation"].(string); ok {
			transform = normalizeTransform(value)
		}
		outputs = append(outputs, map[string]any{
			"name":      name,
			"enabled":   enabled,
			"connected": connected,
			"primary":   name == primaryName,
			"mode":      outputCurrentMode(row),
			"modes":     montageModes(row),
			"transform": transform,
			"x":         x,
			"y":         y,
		})
	}
	return map[string]any{
		"outputs":    outputs,
		"configured": len(outputs) > 0,
		"error":      "",
	}
}

func monitorApply(payloadJSON string) int {
	var payload struct {
		Primary string `json:"primary"`
		Outputs []struct {
			Name      string `json:"name"`
			Mode      string `json:"mode"`
			Transform string `json:"transform"`
			X         int    `json:"x"`
			Y         int    `json:"y"`
		} `json:"outputs"`
	}
	if err := json.Unmarshal([]byte(payloadJSON), &payload); err != nil {
		fmt.Fprintln(os.Stderr, "monitors: JSON inválido")
		return 2
	}
	if len(payload.Outputs) == 0 {
		fmt.Fprintln(os.Stderr, "monitors: no hay salidas en la configuración")
		return 2
	}
	kscreen := kdeutil.Which("kscreen-doctor")
	if kscreen == "" {
		fmt.Fprintln(os.Stderr, "monitors: kscreen-doctor no está instalado")
		return 1
	}
	current, ok := kscreenOutputs()
	if !ok {
		fmt.Fprintln(os.Stderr, "monitors: no se pudieron consultar las salidas")
		return 1
	}
	known := map[string]bool{}
	for _, row := range current {
		if name, _ := row["name"].(string); name != "" {
			known[name] = true
		}
	}
	args := []string{}
	priority := 2
	foundPrimary := false
	if payload.Primary != "" && !known[payload.Primary] {
		fmt.Fprintf(os.Stderr, "monitors: salida principal desconocida: %s\n", payload.Primary)
		return 2
	}
	for _, output := range payload.Outputs {
		if output.Name == "" || !known[output.Name] {
			fmt.Fprintf(os.Stderr, "monitors: salida desconocida: %s\n", output.Name)
			return 2
		}
		args = append(args, "output."+output.Name+".enabled")
		if output.Mode != "" {
			args = append(args, "output."+output.Name+".mode."+output.Mode)
		}
		args = append(args, "output."+output.Name+".rotation."+kscreenRotation(output.Transform))
		args = append(args, "output."+output.Name+".position."+strconv.Itoa(output.X)+","+strconv.Itoa(output.Y))
		if output.Name == payload.Primary {
			args = append(args, "output."+output.Name+".priority.1")
			foundPrimary = true
		} else {
			args = append(args, fmt.Sprintf("output.%s.priority.%d", output.Name, priority))
			priority++
		}
	}
	if payload.Primary != "" && !foundPrimary {
		args = append(args, "output."+payload.Primary+".priority.1")
	}
	res := kdeutil.Run(kscreen, args...)
	if res.Code != 0 {
		detail := strings.TrimSpace(res.Stderr)
		if detail == "" {
			detail = fmt.Sprintf("código %d", res.Code)
		}
		fmt.Fprintf(os.Stderr, "monitors: kscreen-doctor falló: %s\n", detail)
		return 1
	}
	return 0
}
