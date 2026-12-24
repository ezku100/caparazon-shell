package main

import (
	"encoding/json"
	"os"
	"os/signal"
	"path/filepath"
	"strings"
	"syscall"

	"caparazon/backend/internal/kdeutil"
)

const busKWin = "org.kde.KWin"

func activeOutput() string {
	busctl := kdeutil.Which("busctl")
	if busctl == "" {
		return ""
	}
	res := kdeutil.Run(busctl, "--user", "call", busKWin, "/KWin", busKWin, "activeOutputName")
	if res.Code != 0 {
		return ""
	}
	if strings.Contains(res.Stdout, `"`) {
		parts := strings.SplitN(res.Stdout, `"`, 3)
		if len(parts) >= 2 {
			return parts[1]
		}
	}
	return ""
}

func primaryOutput() string {
	kscreen := kdeutil.Which("kscreen-doctor")
	if kscreen == "" {
		return activeOutput()
	}
	res := kdeutil.Run(kscreen, "--json", "-o")
	raw := res.Stdout
	start := strings.Index(raw, "{")
	end := strings.LastIndex(raw, "}")
	if start < 0 || end <= start {
		return activeOutput()
	}
	var doc map[string]any
	if err := json.Unmarshal([]byte(raw[start:end+1]), &doc); err != nil {
		return activeOutput()
	}
	outs, ok := doc["outputs"].([]any)
	if !ok {
		return activeOutput()
	}
	bestName := ""
	bestPriority := 0.0
	for _, item := range outs {
		out, ok := item.(map[string]any)
		if !ok {
			continue
		}
		name, _ := out["name"].(string)
		if name == "" {
			continue
		}
		if enabled, ok := out["enabled"].(bool); ok && !enabled {
			continue
		}
		if connected, ok := out["connected"].(bool); ok && !connected {
			continue
		}
		priority, ok := out["priority"].(float64)
		if !ok || priority <= 0 {
			continue
		}
		if bestName == "" || priority < bestPriority {
			bestName = name
			bestPriority = priority
		}
	}
	if bestName != "" {
		return bestName
	}
	return activeOutput()
}

func windowsCachePath() string {
	return filepath.Join(kdeutil.Home(), ".cache", "ezku-desktops.json")
}

func windowsCacheIsCurrent(path string, data map[string]any) bool {
	bootID := kdeutil.ReadBootID()
	cached, _ := data["bootId"].(string)
	if bootID != "" && cached != "" {
		return cached == bootID
	}
	started := kdeutil.BootTime()
	if started <= 0 {
		return true
	}
	info, err := os.Stat(path)
	if err != nil {
		return false
	}
	return float64(info.ModTime().UnixNano())/1e9 >= started
}

func workspacesState() map[string]any {
	state := map[string]any{
		"current":           "",
		"desktops":          []any{},
		"occupied":          []any{},
		"perOutput":         map[string]any{},
		"focusedScreen":     "",
		"occupiedPerOutput": map[string]any{},
		"perOutputDesktops": map[string]any{},
	}
	busctl := kdeutil.Which("busctl")
	if busctl == "" {
		return state
	}
	desks := kdeutil.Run(busctl, "--user", "--json=short", "call", busKWin,
		"/VirtualDesktopManager", "org.freedesktop.DBus.Properties", "Get", "ss",
		"org.kde.KWin.VirtualDesktopManager", "desktops")
	current := kdeutil.Run(busctl, "--user", "--json=short", "call", busKWin,
		"/VirtualDesktopManager", "org.freedesktop.DBus.Properties", "Get", "ss",
		"org.kde.KWin.VirtualDesktopManager", "current")
	type envelope struct {
		Data []struct {
			Data json.RawMessage `json:"data"`
		} `json:"data"`
	}
	var deskDoc envelope
	if json.Unmarshal([]byte(desks.Stdout), &deskDoc) == nil && len(deskDoc.Data) > 0 {
		var rows []any
		if json.Unmarshal(deskDoc.Data[0].Data, &rows) == nil {
			list := make([]any, 0, len(rows))
			for _, row := range rows {
				entry, ok := row.([]any)
				if !ok || len(entry) < 3 {
					continue
				}
				pos := 0
				if f, ok := entry[0].(float64); ok {
					pos = int(f)
				}
				list = append(list, map[string]any{
					"pos":  pos,
					"id":   stringify(entry[1]),
					"name": stringify(entry[2]),
				})
			}
			state["desktops"] = list
		}
	}
	var curDoc envelope
	if json.Unmarshal([]byte(current.Stdout), &curDoc) == nil && len(curDoc.Data) > 0 {
		var value any
		if json.Unmarshal(curDoc.Data[0].Data, &value) == nil {
			state["current"] = stringify(value)
		}
	}
	path := windowsCachePath()
	if cache, err := kdeutil.ReadJSONMap(path); err == nil && windowsCacheIsCurrent(path, cache) {
		if occupied, ok := cache["occupied"].([]any); ok {
			list := make([]string, 0, len(occupied))
			for _, item := range occupied {
				if s, ok := item.(string); ok {
					list = append(list, s)
				}
			}
			state["occupied"] = list
		}
		if perOutput, ok := cache["perOutput"].(map[string]any); ok {
			out := map[string]any{}
			for k, v := range perOutput {
				if s, ok := v.(string); ok {
					out[k] = s
				}
			}
			state["perOutput"] = out
		}
		if focused, ok := cache["focusedScreen"].(string); ok {
			state["focusedScreen"] = focused
		}
		if occPerOutput, ok := cache["occupiedPerOutput"].(map[string]any); ok {
			out := map[string]any{}
			for k, v := range occPerOutput {
				if arr, ok := v.([]any); ok {
					list := make([]string, 0, len(arr))
					for _, item := range arr {
						if s, ok := item.(string); ok {
							list = append(list, s)
						}
					}
					out[k] = list
				}
			}
			state["occupiedPerOutput"] = out
		}
	}
	return state
}

func stringify(value any) string {
	switch typed := value.(type) {
	case string:
		return typed
	case float64:
		return json.Number(formatFloat(typed)).String()
	case nil:
		return ""
	default:
		raw, _ := json.Marshal(typed)
		return string(raw)
	}
}

func formatFloat(value float64) string {
	raw, _ := json.Marshal(value)
	return string(raw)
}

func watchWorkspaces() int {
	monitor := kdeutil.Which("dbus-monitor")
	if monitor == "" {
		return 1
	}
	cmd := execCommand(monitor, "--session",
		"type='signal',interface='org.kde.KWin.VirtualDesktopManager'")
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return 1
	}
	if err := cmd.Start(); err != nil {
		return 1
	}
	signals := make(chan os.Signal, 1)
	signal.Notify(signals, syscall.SIGTERM, syscall.SIGINT)
	go func() {
		<-signals
		_ = cmd.Process.Kill()
	}()
	scanner := newLineScanner(stdout)
	for scanner.Scan() {
		kdeutil.PrintJSON(workspacesState())
	}
	_ = cmd.Process.Kill()
	_ = cmd.Wait()
	return 0
}
