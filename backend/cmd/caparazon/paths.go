package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

func expandAbsolute(raw string) string {
	return kdeutil.Abs(kdeutil.ExpandHome(strings.TrimSpace(raw)))
}

func readUpdateConf() (map[string]any, error) {
	path := updateConfPath()
	raw, err := os.ReadFile(path)
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fail(fmt.Sprintf("No se pudo leer update.conf (%s): %v", path, err), 1)
	}
	stripped := strings.TrimSpace(string(raw))
	if stripped == "" {
		return map[string]any{}, nil
	}
	if strings.HasPrefix(stripped, "{") {
		var data map[string]any
		if err := json.Unmarshal([]byte(stripped), &data); err != nil {
			return nil, fail(fmt.Sprintf("update.conf no es JSON válido (%s): %v", path, err), 1)
		}
		if data == nil {
			return nil, fail(fmt.Sprintf("update.conf debe contener un objeto JSON (%s).", path), 1)
		}
		return data, nil
	}
	data := map[string]any{}
	for _, rawLine := range strings.Split(string(raw), "\n") {
		line := strings.TrimSpace(rawLine)
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "export ") {
			line = strings.TrimSpace(strings.TrimPrefix(line, "export "))
		}
		key, value, found := strings.Cut(line, "=")
		if !found {
			continue
		}
		key = strings.TrimSpace(key)
		value = strings.TrimSpace(value)
		if len(value) >= 2 && value[0] == value[len(value)-1] && (value[0] == '"' || value[0] == '\'') {
			value = value[1 : len(value)-1]
		}
		if key != "" {
			data[key] = value
		}
	}
	return data, nil
}

func repoFromEnv() string {
	for _, variable := range []string{"CAPARAZON_REPO"} {
		if value := strings.TrimSpace(os.Getenv(variable)); value != "" {
			return expandAbsolute(value)
		}
	}
	return ""
}

func repoFromConf(conf map[string]any) string {
	if conf == nil {
		return ""
	}
	if value, ok := conf["repo"].(string); ok && strings.TrimSpace(value) != "" {
		return expandAbsolute(value)
	}
	return ""
}

func findRepoInCwd() string {
	current, err := os.Getwd()
	if err != nil {
		return ""
	}
	current, err = filepath.Abs(current)
	if err != nil {
		return ""
	}
	for {
		if fileExists(filepath.Join(current, "install.sh")) && fileExists(filepath.Join(current, "shell.qml")) {
			return current
		}
		parent := filepath.Dir(current)
		if parent == current {
			return ""
		}
		current = parent
	}
}

func detectRepo() string {
	if repo := repoFromEnv(); repo != "" {
		return repo
	}
	if conf, err := readUpdateConf(); err == nil && conf != nil {
		if repo := repoFromConf(conf); repo != "" {
			return repo
		}
	}
	return findRepoInCwd()
}

func repoRootFromScript() string {
	exe, err := os.Executable()
	if err != nil {
		return ""
	}
	dir := filepath.Dir(exe)
	for {
		if fileExists(filepath.Join(dir, "shell.qml")) && dirExists(filepath.Join(dir, "backend")) {
			return dir
		}
		parent := filepath.Dir(dir)
		if parent == dir {
			return ""
		}
		dir = parent
	}
}

func shellFromConf(conf map[string]any) string {
	if conf == nil {
		return ""
	}
	value, ok := conf["shell"].(string)
	if !ok || strings.TrimSpace(value) == "" {
		return ""
	}
	candidate := expandAbsolute(value)
	if fileExists(filepath.Join(candidate, "shell.qml")) {
		return candidate
	}
	return ""
}

func resolveRepoFile(relative string) string {
	var candidates []string
	if repo := detectRepo(); repo != "" {
		candidates = append(candidates, filepath.Join(repo, relative))
	}
	if shell := detectShell(); shell != "" {
		candidates = append(candidates, filepath.Join(shell, relative))
	}
	if conf, err := readUpdateConf(); err == nil {
		if shell := shellFromConf(conf); shell != "" {
			candidates = append(candidates, filepath.Join(shell, relative))
		}
	}
	if repo := repoRootFromScript(); repo != "" {
		candidates = append(candidates, filepath.Join(repo, relative))
	}
	seen := map[string]bool{}
	for _, candidate := range candidates {
		if seen[candidate] {
			continue
		}
		seen[candidate] = true
		if fileExists(candidate) {
			return candidate
		}
	}
	return ""
}

func shellRootFromLauncher(launcher string) string {
	if launcher == "" {
		return ""
	}
	path := kdeutil.ExpandHome(launcher)
	if filepath.Base(path) != "caparazon-shell" && filepath.Base(filepath.Dir(path)) != "scripts" {
		return ""
	}
	root := filepath.Dir(filepath.Dir(path))
	if fileExists(filepath.Join(root, "shell.qml")) {
		return root
	}
	return ""
}

func shellFromExecValue(value string) string {
	raw := strings.TrimSpace(value)
	if raw == "" {
		return ""
	}
	if strings.HasPrefix(raw, "-") {
		raw = strings.TrimSpace(raw[1:])
	}
	tokens := splitShellWords(raw)
	for _, token := range tokens {
		token = strings.Trim(token, `"'`)
		if strings.HasSuffix(token, "/scripts/caparazon-shell") {
			if root := shellRootFromLauncher(token); root != "" {
				return root
			}
		}
	}
	for index, token := range tokens {
		token = strings.Trim(token, `"'`)
		if token == "-p" && index+1 < len(tokens) {
			candidate := kdeutil.ExpandHome(strings.Trim(tokens[index+1], `"'`))
			if fileExists(filepath.Join(candidate, "shell.qml")) {
				return candidate
			}
		}
	}
	return ""
}

func splitShellWords(text string) []string {
	var tokens []string
	var current strings.Builder
	inSingle := false
	inDouble := false
	escaped := false
	flush := func() {
		if current.Len() > 0 {
			tokens = append(tokens, current.String())
			current.Reset()
		}
	}
	for _, r := range text {
		if escaped {
			current.WriteRune(r)
			escaped = false
			continue
		}
		if r == '\\' && !inSingle {
			escaped = true
			continue
		}
		if r == '\'' && !inDouble {
			inSingle = !inSingle
			continue
		}
		if r == '"' && !inSingle {
			inDouble = !inDouble
			continue
		}
		if (r == ' ' || r == '\t') && !inSingle && !inDouble {
			flush()
			continue
		}
		current.WriteRune(r)
	}
	flush()
	return tokens
}

func shellFromUnitFile() string {
	path := filepath.Join(kdeutil.ConfigHome(), "systemd", "user", serviceName)
	raw := kdeutil.ReadFile(path)
	for _, line := range strings.Split(raw, "\n") {
		stripped := strings.TrimSpace(line)
		if strings.HasPrefix(stripped, "ExecStart=") {
			if found := shellFromExecValue(strings.TrimPrefix(stripped, "ExecStart=")); found != "" {
				return found
			}
		}
	}
	return ""
}

func shellFromAutostart() string {
	path := filepath.Join(kdeutil.ConfigHome(), "autostart", "caparazon.desktop")
	raw := kdeutil.ReadFile(path)
	for _, line := range strings.Split(raw, "\n") {
		stripped := strings.TrimSpace(line)
		if strings.HasPrefix(stripped, "Exec=") {
			if found := shellFromExecValue(strings.TrimPrefix(stripped, "Exec=")); found != "" {
				return found
			}
		}
	}
	return ""
}

func shellFromDefaultDir() string {
	fallback := filepath.Join(kdeutil.ConfigHome(), "quickshell", "caparazon")
	if fileExists(filepath.Join(fallback, "shell.qml")) {
		return fallback
	}
	return ""
}

func systemctlEnabled() bool {
	switch strings.ToLower(strings.TrimSpace(os.Getenv("CAPARAZON_NO_SYSTEMCTL"))) {
	case "1", "true", "yes", "on", "si", "sí":
		return false
	default:
		return true
	}
}

func systemctlBin() string {
	if !systemctlEnabled() {
		return ""
	}
	return kdeutil.Which("systemctl")
}

func shellFromWrapper() string {
	wrapper := kdeutil.FindAny("caparazon-shell-path")
	if wrapper == "" {
		return ""
	}
	if !systemctlEnabled() {
		content := kdeutil.ReadFile(wrapper)
		if strings.Contains(content, "systemctl") {
			return ""
		}
	}
	res := kdeutil.RunTimeout(4e9, wrapper)
	if res.Code != 0 {
		return ""
	}
	lines := strings.Split(res.Stdout, "\n")
	for i := len(lines) - 1; i >= 0; i-- {
		candidate := kdeutil.ExpandHome(strings.TrimSpace(lines[i]))
		if candidate == "" {
			continue
		}
		if fileExists(filepath.Join(candidate, "shell.qml")) {
			return candidate
		}
	}
	return ""
}

func detectShell() string {
	for _, detector := range []func() string{
		shellFromUnitFile,
		shellFromAutostart,
		shellFromDefaultDir,
		shellFromWrapper,
	} {
		if found := detector(); found != "" {
			return found
		}
	}
	if conf, err := readUpdateConf(); err == nil {
		return shellFromConf(conf)
	}
	return ""
}

func detectVersion() string {
	var candidates []string
	if repo := detectRepo(); repo != "" {
		candidates = append(candidates, filepath.Join(repo, "version"), filepath.Join(repo, "VERSION"))
	}
	if shell := detectShell(); shell != "" {
		candidates = append(candidates, filepath.Join(shell, "version"), filepath.Join(shell, "VERSION"))
	}
	if repo := repoRootFromScript(); repo != "" {
		candidates = append(candidates, filepath.Join(repo, "version"), filepath.Join(repo, "VERSION"))
	}
	for _, candidate := range candidates {
		raw := kdeutil.ReadFile(candidate)
		if strings.TrimSpace(raw) != "" {
			lines := strings.Split(strings.TrimSpace(raw), "\n")
			return strings.TrimSpace(lines[0])
		}
	}
	return defaultVersion
}

func fileExists(path string) bool {
	info, err := os.Stat(path)
	return err == nil && !info.IsDir()
}

func dirExists(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.IsDir()
}

func isExecutable(path string) bool {
	info, err := os.Stat(path)
	return err == nil && !info.IsDir() && info.Mode()&0o111 != 0
}

// findBinary busca en PATH y en ~/.local/bin (kdeutil.Which ya lo hace).
func findBinary(name string) string {
	return kdeutil.Which(name)
}

func findWMCommand() []string {
	wm := kdeutil.FindAny("caparazon-wm")
	if wm != "" {
		return []string{wm}
	}
	if repo := detectRepo(); repo != "" {
		for _, candidate := range []string{
			filepath.Join(repo, "backend", "bin", "caparazon-wm"),
			filepath.Join(repo, "integration", "bin", "caparazon-wm"),
		} {
			if info, err := os.Stat(candidate); err == nil && !info.IsDir() && info.Mode()&0o111 != 0 {
				return []string{candidate}
			}
		}
	}
	return nil
}

func detectCompositor() string {
	command := findWMCommand()
	if len(command) == 0 {
		return "desconocido"
	}
	res := kdeutil.RunTimeout(5e9, command[0], "detect")
	if res.Code != 0 {
		return "desconocido"
	}
	lines := []string{}
	for _, line := range strings.Split(res.Stdout, "\n") {
		if trimmed := strings.TrimSpace(line); trimmed != "" {
			lines = append(lines, trimmed)
		}
	}
	if len(lines) > 0 {
		return lines[len(lines)-1]
	}
	return "desconocido"
}

var (
	profileIDsRe = regexp.MustCompile(`(?s)PROFILE_IDS\s*=\s*\[(.*?)\]`)
	profileRe    = regexp.MustCompile(`\{\s*id:\s*"([^"]+)",\s*name:\s*"([^"]*)"`)
	descRe       = regexp.MustCompile(`description:\s*"((?:\\.|[^"\\])*)"`)
)

var fallbackProfiles = []string{
	"caparazon", "dotsquared", "frutiger-aero", "frutiger-aqua", "gnome",
	"liquid-glass", "manga", "retro", "lithic", "material", "adwaita", "fluent",
}

type profileInfo struct {
	ID          string
	Name        string
	Description string
}

func availableProfiles() []profileInfo {
	path := resolveRepoFile(filepath.Join("theme", "StyleProfiles.js"))
	text := ""
	if path != "" {
		text = kdeutil.ReadFile(path)
	}
	if text == "" {
		out := make([]profileInfo, 0, len(fallbackProfiles))
		for _, id := range fallbackProfiles {
			out = append(out, profileInfo{ID: id, Name: id})
		}
		return out
	}
	ids := []string{}
	if match := profileIDsRe.FindStringSubmatch(text); match != nil {
		for _, sub := range regexp.MustCompile(`"([^"]+)"`).FindAllStringSubmatch(match[1], -1) {
			ids = append(ids, sub[1])
		}
	}
	info := map[string]profileInfo{}
	matches := profileRe.FindAllStringSubmatchIndex(text, -1)
	for _, match := range matches {
		id := text[match[2]:match[3]]
		name := strings.ReplaceAll(text[match[4]:match[5]], `\"`, `"`)
		tailEnd := match[1] + 1800
		if tailEnd > len(text) {
			tailEnd = len(text)
		}
		tail := text[match[1]:tailEnd]
		desc := ""
		if dm := descRe.FindStringSubmatch(tail); dm != nil {
			desc = strings.ReplaceAll(dm[1], `\"`, `"`)
		}
		info[id] = profileInfo{ID: id, Name: name, Description: desc}
	}
	if len(ids) == 0 {
		for id := range info {
			ids = append(ids, id)
		}
		if len(ids) == 0 {
			ids = fallbackProfiles
		}
	}
	out := make([]profileInfo, 0, len(ids))
	for _, id := range ids {
		entry, ok := info[id]
		if !ok {
			entry = profileInfo{ID: id, Name: id}
		}
		out = append(out, entry)
	}
	return out
}

func validateProfileID(value string) (string, error) {
	normalized := strings.ToLower(strings.TrimSpace(value))
	valid := map[string]bool{}
	ids := []string{}
	for _, profile := range availableProfiles() {
		valid[profile.ID] = true
		ids = append(ids, profile.ID)
	}
	if !valid[normalized] {
		return "", fail(fmt.Sprintf("Perfil visual inválido: %q. Disponibles: %s", value, strings.Join(ids, ", ")), 2)
	}
	return normalized, nil
}
