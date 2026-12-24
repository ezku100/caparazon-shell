package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"math"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"

	"caparazon/backend/internal/kdeutil"
)

const (
	recordApp              = "com.dec05eba.gpu_screen_recorder"
	recordCommand          = "gpu-screen-recorder"
	recordBackendSpectacle = "spectacle"
	recordBackendFlatpak   = "flatpak"
)

var recordOptionValues = map[string][]string{
	"resolution": {"native", "1080p", "720p"},
	"fps":        {"30", "60"},
	"cursor":     {"yes", "no"},
	"codec":      {"h264", "hevc", "vp9", "av1"},
	"audio":      {"system", "microphone", "none"},
}

var recordOptionDefaults = map[string]string{
	"resolution": "native",
	"fps":        "60",
	"cursor":     "yes",
	"codec":      "h264",
	"audio":      "system",
}

func recordStatePath() string {
	return filepath.Join(kdeutil.CacheHome(), "caparazon", "record.json")
}

func recordSocketPath() string {
	return strings.TrimSuffix(recordStatePath(), filepath.Ext(recordStatePath())) + ".sock"
}

func recordSettingsPath() string {
	return filepath.Join(kdeutil.ConfigHome(), "caparazon", "record.json")
}

func contains(list []string, value string) bool {
	for _, item := range list {
		if item == value {
			return true
		}
	}
	return false
}

func recordOptions() map[string]string {
	options := map[string]string{}
	for key, value := range recordOptionDefaults {
		options[key] = value
	}
	stored, err := kdeutil.ReadJSONMap(recordSettingsPath())
	if err != nil {
		return options
	}
	for key, allowed := range recordOptionValues {
		if value, ok := stored[key].(string); ok && contains(allowed, value) {
			options[key] = value
		}
	}
	return options
}

func recordBackend() string {
	if kdeutil.Which("spectacle") != "" {
		return recordBackendSpectacle
	}
	if kdeutil.Which("flatpak") != "" {
		return recordBackendFlatpak
	}
	return ""
}

func recordSettingsPayload() map[string]any {
	options := recordOptions()
	payload := map[string]any{
		"available": kdeutil.Which("spectacle") != "" || kdeutil.Which("flatpak") != "",
	}
	for key, value := range options {
		payload[key] = value
	}
	return payload
}

func recordSettings() int {
	kdeutil.PrintJSON(recordSettingsPayload())
	return 0
}

func recordSet(key, value string) int {
	allowed, ok := recordOptionValues[key]
	if !ok {
		fmt.Fprintf(os.Stderr, "record: opción desconocida: %s\n", key)
		return 2
	}
	if !contains(allowed, value) {
		fmt.Fprintf(os.Stderr, "record: valor inválido para %s: %s\n", key, value)
		return 2
	}
	options := recordOptions()
	options[key] = value
	payload := map[string]any{}
	for k, v := range options {
		payload[k] = v
	}
	if err := kdeutil.WriteJSON(recordSettingsPath(), payload); err != nil {
		fmt.Fprintf(os.Stderr, "record: no se pudo guardar la configuración: %v\n", err)
		return 1
	}
	kdeutil.PrintJSON(recordSettingsPayload())
	return 0
}

func readRecordState() map[string]any {
	data, err := kdeutil.ReadJSONMap(recordStatePath())
	if err != nil {
		return nil
	}
	return data
}

func writeRecordState(state map[string]any) {
	if err := kdeutil.WriteJSON(recordStatePath(), state); err != nil {
		fmt.Fprintf(os.Stderr, "record: no se pudo guardar el estado: %v\n", err)
	}
}

func clearRecordState() {
	_ = os.Remove(recordStatePath())
	_ = os.Remove(recordSocketPath())
}

func pidAlive(pid int) bool {
	if pid <= 0 {
		return false
	}
	err := syscall.Kill(pid, 0)
	return err == nil || err == syscall.EPERM
}

func recordLive(state map[string]any) bool {
	if state == nil {
		return false
	}
	pid := intValue(state["pid"])
	return pid > 0 && pidAlive(pid)
}

func intValue(value any) int {
	switch typed := value.(type) {
	case float64:
		return int(typed)
	case int:
		return typed
	case int64:
		return int(typed)
	case json.Number:
		n, _ := typed.Int64()
		return int(n)
	default:
		return 0
	}
}

func floatValue(value any) float64 {
	switch typed := value.(type) {
	case float64:
		return typed
	case int:
		return float64(typed)
	case json.Number:
		f, _ := typed.Float64()
		return f
	default:
		return 0
	}
}

func recordOutput() string {
	output := activeOutput()
	if output == "" {
		return "portal"
	}
	return output
}

func recordOptionFlags(options map[string]string) []string {
	flags := []string{}
	switch options["resolution"] {
	case "1080p":
		flags = append(flags, "-s", "1920x1080")
	case "720p":
		flags = append(flags, "-s", "1280x720")
	}
	flags = append(flags, "-f", options["fps"], "-cursor", options["cursor"], "-k", options["codec"])
	switch options["audio"] {
	case "system":
		flags = append(flags, "-a", "default_output")
	case "microphone":
		flags = append(flags, "-a", "default_input")
	}
	return flags
}

func recordFlatpakCommand(output, path, socketPath string) ([]string, bool) {
	flatpak := kdeutil.Which("flatpak")
	if flatpak == "" {
		return nil, false
	}
	args := []string{"run", "--command=gpu-screen-recorder", recordApp, "-w", output}
	args = append(args, recordOptionFlags(recordOptions())...)
	args = append(args, "-ipc", socketPath, "-o", path)
	return append([]string{flatpak}, args...), true
}

func spectacleRecordCommand(path string) ([]string, bool) {
	spectacle := kdeutil.Which("spectacle")
	if spectacle == "" {
		return nil, false
	}
	return []string{spectacle, "-n", "-R", "s", "-o", path}, true
}

func spectacleSNITarget() (string, string, bool) {
	qdbus := kdeutil.FindAny("qdbus6", "qdbus")
	if qdbus == "" {
		return "", "", false
	}
	listed := kdeutil.RunTimeout(3*time.Second, qdbus, "org.kde.StatusNotifierWatcher",
		"/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher.RegisteredStatusNotifierItems")
	if listed.Code != 0 {
		return "", "", false
	}
	for _, raw := range strings.Split(listed.Stdout, "\n") {
		item := strings.TrimSpace(raw)
		if item == "" || !strings.Contains(item, "/") {
			continue
		}
		bus, rest, _ := strings.Cut(item, "/")
		itemPath := "/" + rest
		probe := kdeutil.RunTimeout(3*time.Second, qdbus, bus, itemPath, "org.kde.StatusNotifierItem.Id")
		if probe.Code == 0 && strings.TrimSpace(probe.Stdout) == "Spectacle" {
			return bus, itemPath, true
		}
	}
	return "", "", false
}

func spectacleFinish() bool {
	bus, itemPath, ok := spectacleSNITarget()
	if !ok {
		return false
	}
	if gdbus := kdeutil.Which("gdbus"); gdbus != "" {
		res := kdeutil.RunTimeout(3*time.Second, gdbus, "call", "--session", "--dest", bus,
			"--object-path", itemPath, "--method", "org.kde.StatusNotifierItem.Activate", "0", "0")
		return res.Code == 0
	}
	qdbus := kdeutil.FindAny("qdbus6", "qdbus")
	if qdbus == "" {
		return false
	}
	res := kdeutil.RunTimeout(3*time.Second, qdbus, bus, itemPath, "org.kde.StatusNotifierItem.Activate", "0", "0")
	return res.Code == 0
}

func spawnRecord(command []string) (*exec.Cmd, bool) {
	if len(command) == 0 {
		return nil, false
	}
	cmd := exec.Command(command[0], command[1:]...)
	cmd.Stdin = nil
	cmd.Stdout = nil
	cmd.Stderr = nil
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true}
	if err := cmd.Start(); err != nil {
		return nil, false
	}
	return cmd, true
}

func processDone(cmd *exec.Cmd) bool {
	if cmd == nil || cmd.Process == nil {
		return true
	}
	// WNOHANG: el proceso hijo sigue siendo nuestro hasta que lo esperamos.
	var status syscall.WaitStatus
	pid, err := syscall.Wait4(cmd.Process.Pid, &status, syscall.WNOHANG, nil)
	if err != nil {
		return true
	}
	return pid == cmd.Process.Pid
}

func recordStart() int {
	if recordLive(readRecordState()) {
		fmt.Fprintln(os.Stderr, "record: ya hay una grabación en curso")
		return 1
	}
	clearRecordState()
	backend := recordBackend()
	if backend == "" {
		fmt.Fprintln(os.Stderr, "record: no hay grabador disponible (falta Spectacle o flatpak)")
		return 1
	}
	videos := xdgUserDir("VIDEOS", filepath.Join(kdeutil.Home(), "Videos"))
	folder := filepath.Join(videos, "Grabaciones")
	_ = os.MkdirAll(folder, 0o755)
	path := filepath.Join(folder, "Grabación from "+time.Now().Format("2006-01-02 15-04-05")+".mp4")
	socketPath := recordSocketPath()
	_ = os.Remove(socketPath)
	_ = os.MkdirAll(filepath.Dir(socketPath), 0o755)

	output := ""
	var command []string
	var ok bool
	if backend == recordBackendSpectacle {
		command, ok = spectacleRecordCommand(path)
		if !ok {
			fmt.Fprintln(os.Stderr, "record: Spectacle no está instalado")
			return 1
		}
	} else {
		output = recordOutput()
		command, ok = recordFlatpakCommand(output, path, socketPath)
		if !ok {
			fmt.Fprintln(os.Stderr, "record: flatpak no está instalado")
			return 1
		}
	}
	cmd, ok := spawnRecord(command)
	if !ok {
		fmt.Fprintln(os.Stderr, "record: no se pudo iniciar el grabador")
		return 1
	}
	if backend == recordBackendSpectacle {
		time.Sleep(500 * time.Millisecond)
		if processDone(cmd) {
			fmt.Fprintln(os.Stderr, "record: no se pudo iniciar Spectacle")
			return 1
		}
	} else {
		time.Sleep(400 * time.Millisecond)
		if processDone(cmd) && output != "portal" {
			output = "portal"
			_ = os.Remove(socketPath)
			command, ok = recordFlatpakCommand(output, path, socketPath)
			if !ok {
				fmt.Fprintln(os.Stderr, "record: flatpak no está instalado")
				return 1
			}
			cmd, ok = spawnRecord(command)
			if !ok {
				fmt.Fprintln(os.Stderr, "record: no se pudo iniciar GPU Screen Recorder")
				return 1
			}
			time.Sleep(400 * time.Millisecond)
		}
		if processDone(cmd) {
			fmt.Fprintln(os.Stderr, "record: no se pudo iniciar GPU Screen Recorder")
			return 1
		}
	}
	pid := cmd.Process.Pid
	pgid, err := syscall.Getpgid(pid)
	if err != nil {
		pgid = pid
	}
	_ = cmd.Process.Release()
	state := map[string]any{
		"backend":      backend,
		"pid":          pid,
		"pgid":         pgid,
		"path":         path,
		"started":      time.Now().UnixNano() / 1e9,
		"output":       output,
		"socket":       socketPath,
		"paused":       false,
		"paused_total": 0.0,
	}
	writeRecordState(state)
	kdeutil.PrintJSON(recordStatusDocument(state))
	return 0
}

func recordStop() int {
	state := readRecordState()
	if !recordLive(state) {
		clearRecordState()
		kdeutil.PrintJSON(map[string]any{"recording": false})
		return 0
	}
	pid := intValue(state["pid"])
	pgid := intValue(state["pgid"])
	if pgid <= 0 {
		pgid = pid
	}
	if backend, _ := state["backend"].(string); backend == recordBackendSpectacle {
		if paused, _ := state["paused"].(bool); paused {
			_ = syscall.Kill(pid, syscall.SIGCONT)
		}
		spectacleFinish()
		deadline := time.Now().Add(12 * time.Second)
		for time.Now().Before(deadline) && pidAlive(pid) {
			time.Sleep(100 * time.Millisecond)
		}
		if pidAlive(pid) {
			_ = syscall.Kill(-pgid, syscall.SIGTERM)
			deadline = time.Now().Add(2 * time.Second)
			for time.Now().Before(deadline) && pidAlive(pid) {
				time.Sleep(100 * time.Millisecond)
			}
		}
		if pidAlive(pid) {
			_ = syscall.Kill(-pgid, syscall.SIGKILL)
		}
	} else {
		if err := syscall.Kill(-pgid, syscall.SIGINT); err != nil {
			_ = syscall.Kill(pid, syscall.SIGINT)
		}
		deadline := time.Now().Add(5 * time.Second)
		for time.Now().Before(deadline) && pidAlive(pid) {
			time.Sleep(100 * time.Millisecond)
		}
		if pidAlive(pid) {
			_ = syscall.Kill(-pgid, syscall.SIGTERM)
			deadline = time.Now().Add(2 * time.Second)
			for time.Now().Before(deadline) && pidAlive(pid) {
				time.Sleep(100 * time.Millisecond)
			}
		}
		if pidAlive(pid) {
			_ = syscall.Kill(-pgid, syscall.SIGKILL)
		}
	}
	clearRecordState()
	kdeutil.PrintJSON(map[string]any{"recording": false, "path": state["path"]})
	return 0
}

func recordElapsed(state map[string]any) float64 {
	started := floatValue(state["started"])
	pausedTotal := floatValue(state["paused_total"])
	now := float64(time.Now().UnixNano()) / 1e9
	moment := now
	if paused, _ := state["paused"].(bool); paused {
		if value, ok := state["paused_at"]; ok && value != nil {
			moment = floatValue(value)
		}
	}
	elapsed := moment - started - pausedTotal
	if elapsed < 0 {
		return 0
	}
	return elapsed
}

func round2(value float64) float64 {
	return math.Round(value*100) / 100
}

func recordStatusDocument(state map[string]any) map[string]any {
	paused, _ := state["paused"].(bool)
	return map[string]any{
		"recording": true,
		"pid":       state["pid"],
		"path":      state["path"],
		"started":   state["started"],
		"paused":    paused,
		"elapsed":   round2(recordElapsed(state)),
	}
}

func recordIPC(state map[string]any, name string, data any) bool {
	socketPath, _ := state["socket"].(string)
	if socketPath == "" {
		return false
	}
	deadline := time.Now().Add(time.Second)
	var conn net.Conn
	var err error
	for {
		conn, err = net.DialTimeout("unix", socketPath, 500*time.Millisecond)
		if err == nil {
			break
		}
		if time.Now().After(deadline) {
			return false
		}
		time.Sleep(50 * time.Millisecond)
	}
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	request := map[string]any{"id": 1, "name": name}
	if data != nil {
		request["data"] = data
	}
	raw, _ := json.Marshal(request)
	if _, err := conn.Write(append(raw, '\n')); err != nil {
		return false
	}
	reader := bufio.NewReader(conn)
	line, err := reader.ReadString('\n')
	if err != nil && line == "" {
		return false
	}
	var reply map[string]any
	if json.Unmarshal([]byte(line), &reply) != nil {
		return false
	}
	result, _ := reply["result"].(string)
	return result == "ok"
}

func recordPause() int {
	state := readRecordState()
	if !recordLive(state) {
		clearRecordState()
		fmt.Fprintln(os.Stderr, "record: no hay grabación en curso")
		return 1
	}
	if paused, _ := state["paused"].(bool); paused {
		kdeutil.PrintJSON(recordStatusDocument(state))
		return 0
	}
	pid := intValue(state["pid"])
	if backend, _ := state["backend"].(string); backend == recordBackendSpectacle {
		if err := syscall.Kill(pid, syscall.SIGSTOP); err != nil {
			fmt.Fprintln(os.Stderr, "record: no se pudo pausar la grabación")
			return 1
		}
	} else if !recordIPC(state, "set-paused", true) {
		fmt.Fprintln(os.Stderr, "record: no se pudo pausar la grabación")
		return 1
	}
	state["paused"] = true
	state["paused_at"] = float64(time.Now().UnixNano()) / 1e9
	writeRecordState(state)
	kdeutil.PrintJSON(recordStatusDocument(state))
	return 0
}

func recordResume() int {
	state := readRecordState()
	if !recordLive(state) {
		clearRecordState()
		fmt.Fprintln(os.Stderr, "record: no hay grabación en curso")
		return 1
	}
	if paused, _ := state["paused"].(bool); !paused {
		kdeutil.PrintJSON(recordStatusDocument(state))
		return 0
	}
	pid := intValue(state["pid"])
	if backend, _ := state["backend"].(string); backend == recordBackendSpectacle {
		if err := syscall.Kill(pid, syscall.SIGCONT); err != nil {
			fmt.Fprintln(os.Stderr, "record: no se pudo reanudar la grabación")
			return 1
		}
	} else if !recordIPC(state, "set-paused", false) {
		fmt.Fprintln(os.Stderr, "record: no se pudo reanudar la grabación")
		return 1
	}
	pausedAt := floatValue(state["paused_at"])
	if pausedAt == 0 {
		pausedAt = float64(time.Now().UnixNano()) / 1e9
	}
	pausedTotal := floatValue(state["paused_total"])
	now := float64(time.Now().UnixNano()) / 1e9
	if now > pausedAt {
		pausedTotal += now - pausedAt
	}
	state["paused_total"] = pausedTotal
	delete(state, "paused_at")
	state["paused"] = false
	writeRecordState(state)
	kdeutil.PrintJSON(recordStatusDocument(state))
	return 0
}

func recordStatus() int {
	state := readRecordState()
	if !recordLive(state) {
		clearRecordState()
		kdeutil.PrintJSON(map[string]any{"recording": false})
		return 0
	}
	kdeutil.PrintJSON(recordStatusDocument(state))
	return 0
}

// parsePid se usa en pruebas manuales; mantiene strconv importado.
var _ = strconv.Atoi
