// Persistencia atómica de notificaciones y estado rápido de Caparazón Shell.
// Guarda notifications.json y quick.json en $XDG_CONFIG_HOME/caparazon con
// escritura temporal y rename atómico, serializando lecturas con flock.

package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"html"
	"io"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"syscall"
	"time"
	"unicode"
)

const (
	maxHistory     = 50
	dedupeWindowMS = int64(60_000)
)

var (
	tagRe     = regexp.MustCompile(`(?i)</?[a-z][^>]*>`)
	scriptRe  = regexp.MustCompile(`(?is)<script\b[^>]*>.*?</script\s*>`)
	styleRe   = regexp.MustCompile(`(?is)<style\b[^>]*>.*?</style\s*>`)
	tagStrip  = regexp.MustCompile(`<[^>]*>`)
	urgencyOK = map[string]string{
		"low":      "low",
		"0":        "low",
		"normal":   "normal",
		"1":        "normal",
		"critical": "critical",
		"2":        "critical",
	}
)

type Action struct {
	Identifier string `json:"identifier"`
	Text       string `json:"text"`
}

type Entry struct {
	AppName      string   `json:"appName"`
	Summary      string   `json:"summary"`
	Body         string   `json:"body"`
	AppIcon      string   `json:"appIcon"`
	Image        string   `json:"image"`
	DesktopEntry string   `json:"desktopEntry"`
	Urgency      string   `json:"urgency"`
	Timestamp    int64    `json:"timestamp"`
	Actions      []Action `json:"actions"`
}

type historyPayload struct {
	Version       int     `json:"version"`
	Notifications []Entry `json:"notifications"`
}

type QuickState struct {
	DoNotDisturb bool `json:"doNotDisturb"`
	KeepAwake    bool `json:"keepAwake"`
}

type fingerprint struct {
	appName, summary, body, desktopEntry, urgency string
}

func homeDir() string {
	if home := os.Getenv("HOME"); home != "" {
		return home
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "."
	}
	return home
}

func configDir() string {
	xdg := strings.TrimSpace(os.Getenv("XDG_CONFIG_HOME"))
	var base string
	if xdg != "" {
		base = xdg
	} else {
		base = filepath.Join(homeDir(), ".config")
	}
	return filepath.Join(base, "caparazon")
}

func notificationsPath() string {
	return filepath.Join(configDir(), "notifications.json")
}

func quickPath() string {
	return filepath.Join(configDir(), "quick.json")
}

func cleanText(value interface{}) string {
	text := stringify(value)
	if tagRe.MatchString(text) {
		text = scriptRe.ReplaceAllString(text, " ")
		text = styleRe.ReplaceAllString(text, " ")
		text = tagStrip.ReplaceAllString(text, " ")
	}
	text = html.UnescapeString(text)
	var b strings.Builder
	b.Grow(len(text))
	space := false
	for _, r := range text {
		if unicode.IsSpace(r) {
			space = true
			continue
		}
		if space && b.Len() > 0 {
			b.WriteByte(' ')
		}
		space = false
		b.WriteRune(r)
	}
	return b.String()
}

func stringify(value interface{}) string {
	switch v := value.(type) {
	case nil:
		return ""
	case string:
		return v
	case json.Number:
		return v.String()
	case bool:
		if v {
			return "True"
		}
		return "False"
	case float64:
		return strconv.FormatFloat(v, 'f', -1, 64)
	default:
		return fmt.Sprint(v)
	}
}

func normalizeUrgency(value interface{}) string {
	switch v := value.(type) {
	case nil:
		return "normal"
	case bool:
		return "normal"
	case json.Number:
		text := strings.TrimSpace(v.String())
		if strings.ContainsAny(text, ".eE") {
			return "normal"
		}
		text = strings.TrimLeft(text, "+")
		if normalized, ok := urgencyOK[text]; ok {
			return normalized
		}
		return "normal"
	default:
		text := strings.ToLower(strings.TrimSpace(stringify(value)))
		if normalized, ok := urgencyOK[text]; ok {
			return normalized
		}
		return "normal"
	}
}

func normalizeActions(raw interface{}) []Action {
	actions := make([]Action, 0)
	if text, ok := raw.(string); ok {
		decoded, err := decodeJSON([]byte(text))
		if err != nil {
			return actions
		}
		raw = decoded
	}
	list, ok := raw.([]interface{})
	if !ok {
		return actions
	}
	for _, item := range list {
		obj, ok := item.(map[string]interface{})
		if !ok {
			continue
		}
		var identifierRaw interface{}
		if value, exists := obj["identifier"]; exists {
			identifierRaw = value
		} else if value, exists := obj["id"]; exists {
			identifierRaw = value
		}
		identifier := strings.TrimSpace(stringify(identifierRaw))
		var textRaw interface{}
		if value, exists := obj["text"]; exists {
			textRaw = value
		} else if value, exists := obj["label"]; exists {
			textRaw = value
		} else {
			textRaw = identifierRaw
		}
		text := strings.TrimSpace(stringify(textRaw))
		if identifier == "" && text == "" {
			continue
		}
		if identifier == "" {
			identifier = text
		}
		if text == "" {
			text = identifier
		}
		actions = append(actions, Action{Identifier: identifier, Text: text})
	}
	return actions
}

func normalizeTimestamp(raw interface{}) int64 {
	now := time.Now().UnixMilli()
	if raw == nil {
		return now
	}
	if _, isBool := raw.(bool); isBool {
		return now
	}
	var number float64
	switch v := raw.(type) {
	case json.Number:
		parsed, err := strconv.ParseFloat(strings.TrimSpace(v.String()), 64)
		if err != nil {
			return now
		}
		number = parsed
	case string:
		parsed, err := strconv.ParseFloat(strings.TrimSpace(v), 64)
		if err != nil {
			return now
		}
		number = parsed
	case float64:
		number = v
	case int:
		number = float64(v)
	case int64:
		number = float64(v)
	default:
		return now
	}
	if math.IsNaN(number) || math.IsInf(number, 0) {
		return now
	}
	value := int64(number)
	if value <= 0 {
		return now
	}
	return value
}

func normalizeEntry(raw interface{}) (Entry, bool) {
	obj, ok := raw.(map[string]interface{})
	if !ok {
		return Entry{}, false
	}
	var timestampRaw interface{}
	if value, exists := obj["timestamp"]; exists {
		timestampRaw = value
	} else if value, exists := obj["stamp"]; exists {
		timestampRaw = value
	}
	var actionsRaw interface{}
	if value, exists := obj["actions"]; exists {
		actionsRaw = value
	} else if value, exists := obj["actionsJson"]; exists {
		actionsRaw = value
	}
	urgencyRaw := interface{}("normal")
	if value, exists := obj["urgency"]; exists {
		urgencyRaw = value
	}
	return Entry{
		AppName:      stringify(obj["appName"]),
		Summary:      stringify(obj["summary"]),
		Body:         cleanText(obj["body"]),
		AppIcon:      stringify(obj["appIcon"]),
		Image:        stringify(obj["image"]),
		DesktopEntry: stringify(obj["desktopEntry"]),
		Urgency:      normalizeUrgency(urgencyRaw),
		Timestamp:    normalizeTimestamp(timestampRaw),
		Actions:      normalizeActions(actionsRaw),
	}, true
}

func entryFingerprint(entry Entry) fingerprint {
	return fingerprint{
		appName:      entry.AppName,
		summary:      entry.Summary,
		body:         entry.Body,
		desktopEntry: entry.DesktopEntry,
		urgency:      entry.Urgency,
	}
}

func normalizeHistoryEntries(entries []Entry) []Entry {
	sort.SliceStable(entries, func(i, j int) bool {
		return entries[i].Timestamp > entries[j].Timestamp
	})
	kept := make([]Entry, 0, len(entries))
	for _, entry := range entries {
		if entry.Actions == nil {
			entry.Actions = make([]Action, 0)
		}
		fp := entryFingerprint(entry)
		duplicate := false
		for _, previous := range kept {
			if entryFingerprint(previous) != fp {
				continue
			}
			diff := entry.Timestamp - previous.Timestamp
			if diff < 0 {
				diff = -diff
			}
			if diff <= dedupeWindowMS {
				duplicate = true
				break
			}
		}
		if duplicate {
			continue
		}
		kept = append(kept, entry)
		if len(kept) >= maxHistory {
			break
		}
	}
	return kept
}

func normalizeHistory(raws []interface{}) []Entry {
	entries := make([]Entry, 0, len(raws))
	for _, raw := range raws {
		if entry, ok := normalizeEntry(raw); ok {
			entries = append(entries, entry)
		}
	}
	return normalizeHistoryEntries(entries)
}

func decodeJSON(data []byte) (interface{}, error) {
	decoder := json.NewDecoder(bytes.NewReader(data))
	decoder.UseNumber()
	var value interface{}
	if err := decoder.Decode(&value); err != nil {
		return nil, err
	}
	var extra interface{}
	if err := decoder.Decode(&extra); !errors.Is(err, io.EOF) {
		if err == nil {
			return nil, errors.New("json con datos extra")
		}
		return nil, err
	}
	return value, nil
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

func readJSON(path string) interface{} {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil
	}
	value, err := decodeJSON(data)
	if err != nil {
		return nil
	}
	return value
}

func historyEntriesFromData(data interface{}) []interface{} {
	if list, ok := data.([]interface{}); ok {
		return list
	}
	if obj, ok := data.(map[string]interface{}); ok {
		for _, key := range []string{"notifications", "items", "history"} {
			if list, ok := obj[key].([]interface{}); ok {
				return list
			}
		}
	}
	return nil
}

func ensureParent(path string) error {
	return os.MkdirAll(filepath.Dir(path), 0o755)
}

func withLock(path string, fn func() error) error {
	if err := ensureParent(path); err != nil {
		return err
	}
	lockPath := path + ".lock"
	file, err := os.OpenFile(lockPath, os.O_CREATE|os.O_RDWR, 0o666)
	if err != nil {
		return err
	}
	defer file.Close()
	if err := syscall.Flock(int(file.Fd()), syscall.LOCK_EX); err != nil {
		return err
	}
	defer func() { _ = syscall.Flock(int(file.Fd()), syscall.LOCK_UN) }()
	return fn()
}

func atomicWrite(path string, payload interface{}) error {
	if err := ensureParent(path); err != nil {
		return err
	}
	encoded, err := encodeJSON(payload)
	if err != nil {
		return err
	}
	mode := os.FileMode(0o644)
	if info, err := os.Stat(path); err == nil {
		mode = info.Mode().Perm()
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
	// CreateTemp crea 0600; los JSON de estado los lee la shell y deben quedar
	// legibles (0644) salvo que el archivo existente tuviera otros permisos.
	if err := os.Chmod(tmpName, mode); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func loadNotifications(path string) []Entry {
	if path == "" {
		path = notificationsPath()
	}
	data := readJSON(path)
	return normalizeHistory(historyEntriesFromData(data))
}

func addNotification(entry interface{}, path string) []Entry {
	if path == "" {
		path = notificationsPath()
	}
	normalized, ok := normalizeEntry(entry)
	if !ok {
		return loadNotifications(path)
	}
	var merged []Entry
	_ = withLock(path, func() error {
		existing := loadNotifications(path)
		combined := make([]Entry, 0, len(existing)+1)
		combined = append(combined, normalized)
		combined = append(combined, existing...)
		merged = normalizeHistoryEntries(combined)
		return atomicWrite(path, historyPayload{Version: 1, Notifications: merged})
	})
	if merged == nil {
		return loadNotifications(path)
	}
	return merged
}

func clearNotifications(path string) {
	if path == "" {
		path = notificationsPath()
	}
	_ = withLock(path, func() error {
		return atomicWrite(path, historyPayload{
			Version:       1,
			Notifications: make([]Entry, 0),
		})
	})
}

func coerceBool(value interface{}) bool {
	switch v := value.(type) {
	case bool:
		return v
	case json.Number:
		number, err := strconv.ParseFloat(strings.TrimSpace(v.String()), 64)
		return err == nil && number != 0
	case float64:
		return v != 0
	case int:
		return v != 0
	case int64:
		return v != 0
	case string:
		switch strings.ToLower(strings.TrimSpace(v)) {
		case "1", "true", "yes", "on":
			return true
		}
		return false
	default:
		return false
	}
}

func readQuickRaw(path string) map[string]interface{} {
	data := readJSON(path)
	if obj, ok := data.(map[string]interface{}); ok {
		return obj
	}
	return map[string]interface{}{}
}

func loadQuickState(path string) QuickState {
	if path == "" {
		path = quickPath()
	}
	data := readQuickRaw(path)
	return QuickState{
		DoNotDisturb: coerceBool(data["doNotDisturb"]),
		KeepAwake:    coerceBool(data["keepAwake"]),
	}
}

func saveQuickState(doNotDisturb, keepAwake interface{}, path string) QuickState {
	if path == "" {
		path = quickPath()
	}
	_ = withLock(path, func() error {
		data := readQuickRaw(path)
		data["doNotDisturb"] = coerceBool(doNotDisturb)
		data["keepAwake"] = coerceBool(keepAwake)
		return atomicWrite(path, data)
	})
	return loadQuickState(path)
}

func printJSON(payload interface{}) {
	encoded, err := encodeJSON(payload)
	if err != nil {
		os.Exit(1)
	}
	fmt.Println(string(encoded))
}

func main() {
	args := os.Args[1:]
	if len(args) == 0 {
		os.Exit(2)
	}
	if len(args) > 0 {
		switch args[0] {
		case "set", "merge", "list-move", "list-remove", "scale":
			if err := runConfigCommand(args); err != nil {
				fmt.Fprintln(os.Stderr, "caparazon-state:", err)
				os.Exit(1)
			}
			return
		}
	}
	command := args[0]
	path := ""
	entryText := ""
	hasEntry := false
	doNotDisturb := "false"
	keepAwake := "false"

	for i := 1; i < len(args); i++ {
		arg := args[i]
		next := func() string {
			if i+1 >= len(args) {
				os.Exit(2)
			}
			i++
			return args[i]
		}
		switch {
		case arg == "--path":
			path = next()
		case strings.HasPrefix(arg, "--path="):
			path = strings.TrimPrefix(arg, "--path=")
		case arg == "--entry":
			entryText = next()
			hasEntry = true
		case strings.HasPrefix(arg, "--entry="):
			entryText = strings.TrimPrefix(arg, "--entry=")
			hasEntry = true
		case arg == "--do-not-disturb":
			doNotDisturb = next()
		case strings.HasPrefix(arg, "--do-not-disturb="):
			doNotDisturb = strings.TrimPrefix(arg, "--do-not-disturb=")
		case arg == "--keep-awake":
			keepAwake = next()
		case strings.HasPrefix(arg, "--keep-awake="):
			keepAwake = strings.TrimPrefix(arg, "--keep-awake=")
		default:
			os.Exit(2)
		}
	}

	switch command {
	case "load-history":
		printJSON(historyPayload{
			Version:       1,
			Notifications: loadNotifications(path),
		})
	case "add-history":
		if !hasEntry {
			data, err := io.ReadAll(os.Stdin)
			if err != nil {
				os.Exit(1)
			}
			entryText = string(data)
		}
		entry, err := decodeJSON([]byte(entryText))
		if err != nil {
			os.Exit(1)
		}
		addNotification(entry, path)
	case "clear-history":
		clearNotifications(path)
	case "load-quick":
		printJSON(loadQuickState(path))
	case "save-quick":
		saveQuickState(doNotDisturb, keepAwake, path)
	default:
		os.Exit(2)
	}
}
