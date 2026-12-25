package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

// runConfigCommand atiende las operaciones genéricas de configuración que
// antes resolvían scripts Python incrustados en QML: actualizar una clave,
// fusionar un objeto, reordenar/eliminar entradas de una lista y escribir la
// escala global. Todas leen-modifican-escriben con bloqueo y rename atómico.
func runConfigCommand(args []string) error {
	if len(args) == 0 {
		return errors.New("falta el comando de configuración")
	}
	switch args[0] {
	case "set":
		if len(args) != 4 {
			return errors.New("uso: caparazon-state set <archivo> <clave> <valor>")
		}
		return configSet(args[1], args[2], args[3])
	case "merge":
		if len(args) != 3 {
			return errors.New("uso: caparazon-state merge <archivo> <json>")
		}
		return configMerge(args[1], args[2])
	case "list-move":
		if len(args) != 5 {
			return errors.New("uso: caparazon-state list-move <archivo> <clave> <índice> <delta>")
		}
		return configListMove(args[1], args[2], args[3], args[4])
	case "list-remove":
		if len(args) != 4 {
			return errors.New("uso: caparazon-state list-remove <archivo> <clave> <índice>")
		}
		return configListRemove(args[1], args[2], args[3])
	case "scale":
		if len(args) != 4 {
			return errors.New("uso: caparazon-state scale <scale.env> <dropin> <factor>")
		}
		return configScale(args[1], args[2], args[3])
	default:
		return fmt.Errorf("comando de configuración desconocido: %s", args[0])
	}
}

func readObject(path string) map[string]interface{} {
	if data, ok := readJSON(path).(map[string]interface{}); ok {
		return data
	}
	return map[string]interface{}{}
}

func writeObject(path string, data map[string]interface{}) error {
	return withLock(path, func() error {
		return atomicWrite(path, data)
	})
}

func parseValue(text string) interface{} {
	if value, err := decodeJSON([]byte(text)); err == nil {
		return value
	}
	return text
}

func clampNumber(value interface{}, minimum, maximum float64, fallback float64) float64 {
	number := fallback
	switch parsed := value.(type) {
	case json.Number:
		if float, err := parsed.Float64(); err == nil {
			number = float
		}
	case float64:
		number = parsed
	case string:
		if float, err := strconv.ParseFloat(strings.TrimSpace(parsed), 64); err == nil {
			number = float
		}
	}
	if number < minimum {
		return minimum
	}
	if number > maximum {
		return maximum
	}
	return number
}

func configSet(path, key, rawValue string) error {
	value := parseValue(rawValue)
	switch key {
	case "dockRecolorStrength":
		value = clampNumber(value, 0.2, 1.0, 1.0)
	case "notificationVolume":
		value = json.Number(strconv.FormatInt(int64(clampNumber(value, 0, 100, 100)), 10))
	}
	return withLock(path, func() error {
		data := readObject(path)
		data[key] = value
		return atomicWrite(path, data)
	})
}

func configMerge(path, rawObject string) error {
	value, err := decodeJSON([]byte(rawObject))
	if err != nil {
		return fmt.Errorf("objeto JSON inválido: %w", err)
	}
	patch, ok := value.(map[string]interface{})
	if !ok {
		return errors.New("se esperaba un objeto JSON")
	}
	return withLock(path, func() error {
		data := readObject(path)
		for key, item := range patch {
			data[key] = item
		}
		return atomicWrite(path, data)
	})
}

func listEntries(data map[string]interface{}, key string) []interface{} {
	entries, _ := data[key].([]interface{})
	if entries == nil {
		return make([]interface{}, 0)
	}
	return entries
}

func configListMove(path, key, rawIndex, rawDelta string) error {
	index, err := strconv.Atoi(rawIndex)
	if err != nil {
		return fmt.Errorf("índice inválido: %w", err)
	}
	delta, err := strconv.Atoi(rawDelta)
	if err != nil {
		return fmt.Errorf("desplazamiento inválido: %w", err)
	}
	return withLock(path, func() error {
		data := readObject(path)
		entries := listEntries(data, key)
		destination := index + delta
		if index >= 0 && index < len(entries) && destination >= 0 && destination < len(entries) {
			entries[index], entries[destination] = entries[destination], entries[index]
		}
		data[key] = entries
		return atomicWrite(path, data)
	})
}

func configListRemove(path, key, rawIndex string) error {
	index, err := strconv.Atoi(rawIndex)
	if err != nil {
		return fmt.Errorf("índice inválido: %w", err)
	}
	return withLock(path, func() error {
		data := readObject(path)
		entries := listEntries(data, key)
		if index >= 0 && index < len(entries) {
			entries = append(entries[:index], entries[index+1:]...)
		}
		data[key] = entries
		return atomicWrite(path, data)
	})
}

func atomicWriteText(path, content string) error {
	if err := ensureParent(path); err != nil {
		return err
	}
	dir := filepath.Dir(path)
	tmp, err := os.CreateTemp(dir, "."+filepath.Base(path)+"-*.tmp")
	if err != nil {
		return err
	}
	tmpName := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpName)
		}
	}()
	if _, err := tmp.WriteString(content); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Sync(); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Chmod(tmpName, 0o644); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func scaleEnvironmentFile() string {
	home := homeDir()
	xdg := strings.TrimSpace(os.Getenv("XDG_CONFIG_HOME"))
	if xdg == "" || filepath.Clean(xdg) == filepath.Join(home, ".config") {
		return "EnvironmentFile=-%h/.config/caparazon/scale.env"
	}
	return "EnvironmentFile=-" + filepath.Join(xdg, "caparazon", "scale.env")
}

func configScale(envPath, dropinPath, factor string) error {
	factor = strings.TrimSpace(factor)
	if factor == "" {
		return errors.New("factor de escala vacío")
	}
	if err := atomicWriteText(envPath, "QT_SCALE_FACTOR="+factor+"\n"); err != nil {
		return err
	}
	dropin := "[Service]\n" + scaleEnvironmentFile() + "\n"
	return atomicWriteText(dropinPath, dropin)
}
