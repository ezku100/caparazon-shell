// Guarda el portapapeles de Wayland en un historial JSON pequeño.
//
// wl-paste --watch ejecuta este binario con el contenido actual en stdin cada
// vez que cambia el portapapeles. El archivo se escribe de forma atómica y con
// bloqueo para no perder entradas si llegan dos cambios seguidos.
package main

import (
	"bytes"
	"encoding/json"
	"io"
	"os"
	"path/filepath"
	"strings"
	"syscall"
	"time"
	"unicode/utf8"
)

const (
	maxItems = 40
	maxChars = 100000
)

func cacheDir() string {
	cache := os.Getenv("XDG_CACHE_HOME")
	if cache == "" {
		home := os.Getenv("HOME")
		if home == "" {
			if resolved, err := os.UserHomeDir(); err == nil {
				home = resolved
			} else {
				home = "."
			}
		}
		cache = filepath.Join(home, ".cache")
	}
	return cache
}

func historyPath() string {
	return filepath.Join(cacheDir(), "caparazon", "clipboard-history.json")
}

func decodeJSON(data []byte) interface{} {
	decoder := json.NewDecoder(bytes.NewReader(data))
	decoder.UseNumber()
	var value interface{}
	if err := decoder.Decode(&value); err != nil {
		return nil
	}
	return value
}

func encodeJSON(payload interface{}) ([]byte, error) {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if err := encoder.Encode(payload); err != nil {
		return nil, err
	}
	return bytes.TrimSuffix(buffer.Bytes(), []byte("\n")), nil
}

func load(path string) []interface{} {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil
	}
	decoded := decodeJSON(data)
	obj, ok := decoded.(map[string]interface{})
	if !ok {
		return nil
	}
	items, ok := obj["items"].([]interface{})
	if !ok {
		return nil
	}
	return items
}

func save(path string, items []interface{}) error {
	directory := filepath.Dir(path)
	if err := os.MkdirAll(directory, 0o755); err != nil {
		return err
	}
	encoded, err := encodeJSON(map[string]interface{}{"items": items})
	if err != nil {
		return err
	}
	tmp, err := os.CreateTemp(directory, ".clipboard-*.json")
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
	if _, err := tmp.Write(encoded); err != nil {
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
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func truncateRunes(text string, limit int) string {
	if utf8.RuneCountInString(text) <= limit {
		return text
	}
	count := 0
	for index := range text {
		if count == limit {
			return text[:index]
		}
		count++
	}
	return text
}

func main() {
	raw, err := io.ReadAll(os.Stdin)
	if err != nil || len(raw) == 0 {
		return
	}
	if bytes.IndexByte(raw, 0) >= 0 {
		return
	}
	if !utf8.Valid(raw) {
		return
	}
	text := string(raw)
	if strings.TrimSpace(text) == "" {
		return
	}
	text = truncateRunes(text, maxChars)

	path := historyPath()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return
	}
	lockPath := path + ".lock"
	lock, err := os.OpenFile(lockPath, os.O_CREATE|os.O_RDWR, 0o666)
	if err != nil {
		return
	}
	defer lock.Close()
	if err := syscall.Flock(int(lock.Fd()), syscall.LOCK_EX); err != nil {
		return
	}
	defer func() { _ = syscall.Flock(int(lock.Fd()), syscall.LOCK_UN) }()

	items := make([]interface{}, 0, maxItems)
	for _, item := range load(path) {
		obj, ok := item.(map[string]interface{})
		if !ok {
			continue
		}
		if existing, ok := obj["text"].(string); ok && existing == text {
			continue
		}
		items = append(items, obj)
	}
	entry := map[string]interface{}{
		"text": text,
		"ts":   float64(time.Now().UnixNano()) / 1e9,
	}
	items = append([]interface{}{entry}, items...)
	if len(items) > maxItems {
		items = items[:maxItems]
	}
	_ = save(path, items)
}
