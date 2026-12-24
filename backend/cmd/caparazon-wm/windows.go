package main

import (
	"bufio"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"caparazon/backend/internal/kdeutil"
)

func execCommand(name string, args ...string) *exec.Cmd {
	return exec.Command(name, args...)
}

func newLineScanner(reader io.Reader) *bufio.Scanner {
	return bufio.NewScanner(reader)
}

func windowsState() map[string]any {
	path := windowsCachePath()
	state := map[string]any{
		"appId":  "",
		"title":  "",
		"appIds": []string{},
	}
	data, err := kdeutil.ReadJSONMap(path)
	if err != nil {
		return state
	}
	if !windowsCacheIsCurrent(path, data) {
		return state
	}
	appID := ""
	title := ""
	if active, ok := data["active"].(map[string]any); ok {
		appID, _ = active["class"].(string)
		title, _ = active["caption"].(string)
	}
	appIDs := []string{}
	windowRows := []any{}
	if windows, ok := data["windows"].([]any); ok {
		for _, item := range windows {
			switch typed := item.(type) {
			case map[string]any:
				cid, _ := typed["class"].(string)
				if cid == "" {
					cid, _ = typed["appId"].(string)
				}
				if geometry := bridgeWindowGeometry(typed); geometry != nil {
					windowRows = append(windowRows, geometry)
				}
				if cid != "" {
					appIDs = append(appIDs, cid)
				}
			case string:
				if typed != "" {
					appIDs = append(appIDs, typed)
				}
			}
		}
	}
	state["appId"] = appID
	state["title"] = title
	state["appIds"] = appIDs
	if len(windowRows) > 0 {
		state["windows"] = windowRows
	}
	return state
}

func bridgeWindowGeometry(entry map[string]any) map[string]any {
	x, okX := numberValue(entry["x"])
	y, okY := numberValue(entry["y"])
	width, okW := numberValue(entry["width"])
	height, okH := numberValue(entry["height"])
	if !okX || !okY || !okW || !okH {
		return nil
	}
	appID, _ := entry["class"].(string)
	if appID == "" {
		appID, _ = entry["appId"].(string)
	}
	title, _ := entry["title"].(string)
	if title == "" {
		title, _ = entry["caption"].(string)
	}
	output, _ := entry["output"].(string)
	minimized, _ := entry["minimized"].(bool)
	active, _ := entry["active"].(bool)
	visible := true
	if value, ok := entry["visible"].(bool); ok {
		visible = value
	}
	return map[string]any{
		"appId":     appID,
		"title":     title,
		"x":         int(roundFloat(x)),
		"y":         int(roundFloat(y)),
		"width":     int(roundFloat(width)),
		"height":    int(roundFloat(height)),
		"output":    output,
		"minimized": minimized,
		"visible":   visible,
		"active":    active,
	}
}

func numberValue(value any) (float64, bool) {
	switch typed := value.(type) {
	case float64:
		return typed, true
	case int:
		return float64(typed), true
	case json.Number:
		f, err := typed.Float64()
		return f, err == nil
	default:
		return 0, false
	}
}

func roundFloat(value float64) float64 {
	if value < 0 {
		return float64(int(value - 0.5))
	}
	return float64(int(value + 0.5))
}

func windowsCacheSignature(path string) string {
	raw, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	sum := sha256.Sum256(raw)
	return hex.EncodeToString(sum[:])
}

func watchWindows() int {
	cache := windowsCachePath()
	last := ""
	empty := map[string]any{"appId": "", "title": "", "appIds": []string{}}
	for {
		signature := windowsCacheSignature(cache)
		if signature != last {
			last = signature
			if signature == "" {
				kdeutil.PrintJSON(empty)
			} else {
				kdeutil.PrintJSON(windowsState())
			}
		}
		time.Sleep(250 * time.Millisecond)
	}
}

var (
	safeTarget = regexp.MustCompile(`^[A-Za-z0-9._|-]*$`)
	safeActive = regexp.MustCompile(`^[A-Za-z0-9._-]*$`)
)

func shellRootCandidates() []string {
	var roots []string
	if root := strings.TrimSpace(os.Getenv("CAPARAZON_SHELL_DIR")); root != "" {
		roots = append(roots, root)
	}
	if helper := kdeutil.Which("caparazon-shell-path"); helper != "" {
		res := kdeutil.Run(helper)
		if res.Code == 0 {
			if value := strings.TrimSpace(res.Stdout); value != "" {
				roots = append(roots, value)
			}
		}
	}
	roots = append(roots, filepath.Join(kdeutil.ConfigHome(), "quickshell", "caparazon"))
	return roots
}

func repoRootFromExecutable() string {
	exe, err := os.Executable()
	if err != nil {
		return ""
	}
	dir := filepath.Dir(exe)
	candidates := []string{
		filepath.Dir(filepath.Dir(dir)),
		filepath.Dir(filepath.Dir(filepath.Dir(dir))),
	}
	for _, candidate := range candidates {
		if _, err := os.Stat(filepath.Join(candidate, "shell.qml")); err == nil {
			return candidate
		}
	}
	return ""
}

func kwinWindowActionScript() string {
	var candidates []string
	for _, env := range []string{"CAPARAZON_REPO"} {
		if root := strings.TrimSpace(os.Getenv(env)); root != "" {
			candidates = append(candidates, filepath.Join(kdeutil.ExpandHome(root), "modules", "bar", "KWinWindowAction.js"))
		}
	}
	if root := repoRootFromExecutable(); root != "" {
		candidates = append(candidates, filepath.Join(root, "modules", "bar", "KWinWindowAction.js"))
	}
	if cwd, err := os.Getwd(); err == nil {
		candidates = append(candidates, filepath.Join(cwd, "modules", "bar", "KWinWindowAction.js"))
	}
	for _, root := range shellRootCandidates() {
		candidates = append(candidates, filepath.Join(root, "modules", "bar", "KWinWindowAction.js"))
	}
	candidates = append(candidates, filepath.Join(kdeutil.Home(), ".local", "share", "caparazon-shell", "modules", "bar", "KWinWindowAction.js"))
	for _, path := range candidates {
		if info, err := os.Stat(path); err == nil && !info.IsDir() {
			return path
		}
	}
	return ""
}

func windowAction(active string, candidates []string) int {
	script := kwinWindowActionScript()
	if script == "" {
		fmt.Fprintln(os.Stderr, "caparazon-wm: no encuentro KWinWindowAction.js")
		return 1
	}
	target := strings.Join(candidates, "|")
	if target != "" && !safeTarget.MatchString(target) {
		return 1
	}
	if active != "" && !safeActive.MatchString(active) {
		active = ""
	}
	content := kdeutil.ReadFile(script)
	content = strings.ReplaceAll(content, "__TARGET__", target)
	content = strings.ReplaceAll(content, "__ACTIVE__", active)
	runtimeDir := os.Getenv("XDG_RUNTIME_DIR")
	if runtimeDir == "" {
		runtimeDir = "/tmp"
	}
	tmp := filepath.Join(runtimeDir, fmt.Sprintf("caparazon-window-action-%d.js", os.Getpid()))
	if err := os.WriteFile(tmp, []byte(content), 0o600); err != nil {
		return 1
	}
	defer os.Remove(tmp)
	gdbus := kdeutil.Which("gdbus")
	if gdbus == "" {
		return 1
	}
	steps := [][]string{
		{"call", "--session", "--dest", busKWin, "--object-path", "/Scripting",
			"--method", "org.kde.kwin.Scripting.unloadScript", "caparazon-window-action"},
		{"call", "--session", "--dest", busKWin, "--object-path", "/Scripting",
			"--method", "org.kde.kwin.Scripting.loadScript", tmp, "caparazon-window-action"},
		{"call", "--session", "--dest", busKWin, "--object-path", "/Scripting",
			"--method", "org.kde.kwin.Scripting.start"},
	}
	for _, step := range steps {
		kdeutil.Run(gdbus, step...)
	}
	return 0
}

func workspaceSwitch(index int) int {
	if index < 1 {
		return 1
	}
	qdbus := kdeutil.Which("qdbus6")
	if qdbus == "" {
		return 1
	}
	res := kdeutil.Run(qdbus, "org.kde.KWin", "/KWin", "org.kde.KWin.setCurrentDesktop", fmt.Sprint(index))
	return res.Code
}

func logout() int {
	qdbus := kdeutil.Which("qdbus6")
	if qdbus == "" {
		return 1
	}
	res := kdeutil.Run(qdbus, "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logout")
	return res.Code
}
