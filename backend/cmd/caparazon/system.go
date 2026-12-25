package main

import (
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"caparazon/backend/internal/kdeutil"
)

func serviceState() string {
	systemctl := systemctlBin()
	if systemctl == "" {
		return "unknown"
	}
	res := kdeutil.RunTimeout(5*time.Second, systemctl, "--user", "is-active", serviceName)
	output := strings.TrimSpace(res.Stdout)
	if res.Code == 0 {
		if output != "" {
			return output
		}
		return "active"
	}
	if output != "" {
		return output
	}
	return "inactive"
}

func serviceIsActive() bool {
	systemctl := systemctlBin()
	if systemctl == "" {
		return false
	}
	res := kdeutil.RunTimeout(5*time.Second, systemctl, "--user", "is-active", "--quiet", serviceName)
	return res.Code == 0
}

func runSystemctlAction(action string) (bool, string, int) {
	systemctl := systemctlBin()
	if systemctl == "" {
		return false, "systemctl no está disponible o CAPARAZON_NO_SYSTEMCTL=1 está activo.", 1
	}
	res := kdeutil.RunTimeout(15*time.Second, systemctl, "--user", action, serviceName)
	parts := []string{}
	if strings.TrimSpace(res.Stdout) != "" {
		parts = append(parts, strings.TrimSpace(res.Stdout))
	}
	if strings.TrimSpace(res.Stderr) != "" {
		parts = append(parts, strings.TrimSpace(res.Stderr))
	}
	combined := strings.Join(parts, "\n")
	if res.Code == 0 {
		return true, combined, 0
	}
	if combined == "" {
		combined = fmt.Sprintf("systemctl terminó con código %d", res.Code)
	}
	code := res.Code
	if code < 0 {
		code = 1
	}
	return false, combined, code
}

func noteShellRestart(noRestart bool, hotReload bool) {
	if noRestart {
		if hotReload {
			fmt.Println("Aviso: no se reinició la shell (--no-restart); wallpaper.json se recarga en caliente si está activa.")
		} else {
			fmt.Println("Aviso: no se reinició la shell (--no-restart); reiníciala para aplicar el cambio.")
		}
		return
	}
	if !serviceIsActive() {
		if hotReload {
			fmt.Println("La shell no está activa; wallpaper.json se recarga automáticamente cuando arranque.")
		} else {
			fmt.Println("La shell no está activa; el cambio se aplicará cuando arranque.")
		}
		return
	}
	ok, message, _ := runSystemctlAction("restart")
	if ok {
		if hotReload {
			fmt.Println("La shell se reinició para aplicar el cambio; además wallpaper.json se recarga en caliente.")
		} else {
			fmt.Println("Aviso: la shell se reinició para aplicar el cambio (ThemeStyle no recarga style.json en caliente).")
		}
		if message != "" {
			fmt.Println(message)
		}
		return
	}
	fmt.Fprintf(os.Stderr, "Aviso: no se pudo reiniciar %s: %s\n", serviceName, message)
}

func bashBin() string {
	if found := kdeutil.Which("bash"); found != "" {
		return found
	}
	return "/bin/bash"
}

func runInherit(command []string, description string) (int, error) {
	if len(command) == 0 {
		return 1, fail(fmt.Sprintf("No se encontró el ejecutable para %s", description), 1)
	}
	cmd := exec.Command(command[0], command[1:]...)
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	cmd.Env = os.Environ()
	err := cmd.Run()
	if err != nil {
		if exitErr, ok := err.(*exec.ExitError); ok {
			return exitErr.ExitCode(), nil
		}
		return 1, fail(fmt.Sprintf("No se pudo ejecutar %s: %v", description, err), 1)
	}
	return 0, nil
}

func requireInstallScript(repo string) (string, error) {
	if repo == "" {
		return "", fail("No se encontró el repositorio de Caparazón Shell. Define CAPARAZON_REPO, configura update.conf o ejecuta desde el repositorio.", 1)
	}
	if !dirExists(repo) {
		return "", fail(fmt.Sprintf("El repositorio no existe: %s", repo), 1)
	}
	script := filepath.Join(repo, "install.sh")
	if !fileExists(script) {
		return "", fail(fmt.Sprintf("No existe %s; el repositorio no es válido.", script), 1)
	}
	return script, nil
}

func cmdInstall(args []string) error {
	repo := detectRepo()
	script, err := requireInstallScript(repo)
	if err != nil {
		return err
	}
	code, err := runInherit(append([]string{bashBin(), script}, args...), "install.sh")
	if err != nil {
		return err
	}
	if code != 0 {
		return &cliError{code: code}
	}
	return nil
}

func cmdUninstall(args []string) error {
	assumeYes := false
	purge := false
	for _, arg := range args {
		switch arg {
		case "-y", "--yes":
			assumeYes = true
		case "--purge", "--remove-config", "--borrar-config":
			purge = true
		case "-h", "--help":
			fmt.Println("Uso: caparazon uninstall [--yes|-y] [--purge]\n  --purge borra también la configuración y la caché de usuario.")
			return nil
		default:
			return fail(fmt.Sprintf("Opción desconocida para uninstall: %s", arg), 2)
		}
	}
	if !assumeYes {
		fmt.Println("Esto desinstalará Caparazón Shell. Tu configuración de usuario no se borra.")
		if purge {
			fmt.Println("Con --purge también se borrarán tu configuración y tu caché.")
		}
		fmt.Print("¿Continuar? [s/N] ")
		reply := strings.ToLower(strings.TrimSpace(readLine()))
		if reply != "s" && reply != "si" && reply != "sí" && reply != "y" && reply != "yes" {
			fmt.Println("Desinstalación cancelada.")
			return nil
		}
	}
	scriptPath := ""
	if repo := detectRepo(); repo != "" {
		candidate := filepath.Join(repo, "install.sh")
		if fileExists(candidate) {
			scriptPath = candidate
		}
	}
	if scriptPath != "" {
		code, err := runInherit([]string{bashBin(), scriptPath, "desinstalar"}, "install.sh")
		if err != nil {
			return err
		}
		if code != 0 {
			return &cliError{code: code}
		}
	} else {
		if err := directUninstall(); err != nil {
			return err
		}
	}
	if purge {
		if err := os.RemoveAll(configDir()); err != nil {
			return fail(fmt.Sprintf("No se pudo borrar la configuración (%s): %v", configDir(), err), 1)
		}
		_ = os.RemoveAll(cacheDir())
		fmt.Println("Configuración y caché de usuario eliminadas.")
	}
	return nil
}

func directUninstall() error {
	cfgHome := kdeutil.ConfigHome()
	binDirs := kdeutil.LocalBinDirs()
	if theme := findBinary("caparazon-kde-theme"); theme != "" && strings.HasPrefix(theme, kdeutil.Home()+string(os.PathSeparator)) {
		_ = kdeutil.RunTimeout(15*time.Second, theme, "--uninstall")
	}
	if systemctl := systemctlBin(); systemctl != "" {
		_ = kdeutil.RunTimeout(15*time.Second, systemctl, "--user", "disable", "--now", serviceName)
	}
	paths := []string{
		filepath.Join(cfgHome, "systemd", "user", serviceName),
		filepath.Join(cfgHome, "systemd", "user", "caparazon-shell.service.d", "scale.conf"),
		filepath.Join(cfgHome, "systemd", "user", "caparazon-shell.service.d", "scale-xdg.conf"),
		filepath.Join(cfgHome, "quickshell", "caparazon"),
		filepath.Join(cfgHome, "caparazon", "update.conf"),
		filepath.Join(cfgHome, "caparazon", "app-theme.json"),
		filepath.Join(cfgHome, "caparazon", "app-theme"),
		filepath.Join(cfgHome, "autostart", "caparazon.desktop"),
		filepath.Join(cfgHome, "autostart", "caparazon-guardian.desktop"),
		filepath.Join(cfgHome, "autostart", "ezku-desktops-bridge.desktop"),
		filepath.Join(cfgHome, "plasma-workspace", "env", "10-caparazon-path.sh"),
		filepath.Join(cfgHome, "systemd", "user", "accent-theme.service.d", "10-generate-on-start.conf"),
		filepath.Join(kdeutil.DataHome(), "kwin", "scripts", "ezkudesktops"),
		filepath.Join(kdeutil.DataHome(), "applications", "steamos-gaming-mode.desktop"),
	}
	for _, variant := range []string{"caparazon-shell", "caparazon-shell-oled", "caparazon-shell-perla", "caparazon-shell-ghost", "caparazon-shell-mamba-negra"} {
		paths = append(paths, filepath.Join(cfgHome, "accent-theme", "templates", variant))
		paths = append(paths, filepath.Join(cfgHome, "accent-theme", "templates.d", variant+".toml"))
	}
	for _, path := range paths {
		_ = os.RemoveAll(path)
	}
	_ = os.Remove(filepath.Join(cfgHome, "systemd", "user", "accent-theme.service.d"))
	if info, err := os.Lstat(cacheDir()); err == nil && info.Mode()&os.ModeSymlink != 0 {
		_ = os.Remove(cacheDir())
	}
	if source := filepath.Join(kdeutil.DataHome(), "accent-theme", "source", "install.sh"); fileExists(source) {
		_ = kdeutil.RunTimeout(60*time.Second, bashBin(), source, "desinstalar")
	}
	shortcutDirs := []string{
		filepath.Join(cfgHome, "autostart"),
		filepath.Join(kdeutil.DataHome(), "applications"),
		filepath.Join(kdeutil.DataHome(), "kglobalaccel"),
	}
	for _, dir := range shortcutDirs {
		for _, pattern := range []string{"*caparazon*.desktop", "net.local.caparazon-*.desktop*", "net.local.quickshell-2.desktop*"} {
			matches, _ := filepath.Glob(filepath.Join(dir, pattern))
			for _, match := range matches {
				_ = os.Remove(match)
			}
		}
	}
	binNames := []string{
		"caparazon-wm", "caparazon-wm.py", "caparazon-shell", "caparazon-shell-ipc", "caparazon-shell-path",
		"caparazon", "caparazon-cli", "caparazon-wallpaper", "caparazon-kde-wallpaper",
		"caparazon-kde-theme", "caparazon-deps", "caparazon-spectrumfeed", "caparazon-state",
		"caparazon-clipboard", "caparazon-gcal", "caparazon-lyrics", "caparazon-guardian.sh",
		"caparazon-update-check.sh", "caparazon-update.sh", "ezku-desktops-bootstrap.sh",
		"ezku-desktops-daemon", "ezku-desktops-daemon.py", "niri-solo-maximize",
	}
	for _, dir := range binDirs {
		for _, name := range binNames {
			_ = os.Remove(filepath.Join(dir, name))
		}
	}
	_ = os.Remove(filepath.Join(cfgHome, "systemd", "user", "caparazon-shell.service.d"))
	_ = os.Remove(filepath.Join(cfgHome, "plasma-workspace", "env", "10-caparazon-path.sh"))
	fmt.Println("Caparazón Shell desinstalado. Tu configuración de usuario se conserva.")
	return nil
}

func cmdUpdate(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon update")
			return nil
		}
		return fail(fmt.Sprintf("Opción desconocida para update: %s", arg), 2)
	}
	confPath := updateConfPath()
	if !fileExists(confPath) {
		return fail(fmt.Sprintf("No existe %s. Instala Caparazón Shell con ./install.sh o crea update.conf con las claves repo, branch y shell.", confPath), 1)
	}
	conf, err := readUpdateConf()
	if err != nil {
		return err
	}
	repo := repoFromConf(conf)
	if repo == "" {
		return fail(fmt.Sprintf("update.conf no define «repo» (%s).", confPath), 2)
	}
	if !dirExists(repo) || !dirExists(filepath.Join(repo, ".git")) {
		return fail(fmt.Sprintf("El repositorio configurado no existe o no es un repo git: %s", repo), 2)
	}
	branch := "main"
	if conf != nil {
		if value, ok := conf["branch"].(string); ok && strings.TrimSpace(value) != "" {
			branch = strings.TrimSpace(value)
		}
	}
	git := findBinary("git")
	if git == "" {
		return fail("No se encontró git en el PATH.", 1)
	}
	status := kdeutil.RunTimeout(15*time.Second, git, "-C", repo, "status", "--porcelain", "--untracked-files=no")
	if status.Code != 0 {
		detail := strings.TrimSpace(status.Stderr)
		if detail == "" {
			detail = fmt.Sprintf("código %d", status.Code)
		}
		return fail("No se pudo consultar el estado del repo: "+detail, 1)
	}
	if strings.TrimSpace(status.Stdout) != "" {
		return fail("El repositorio tiene cambios locales sin commit; no se actualiza. Guárdalos o descártalos antes de ejecutar «caparazon update».", 2)
	}
	fmt.Printf("Actualizando %s (rama %s)...\n", repo, branch)
	code, err := runInherit([]string{git, "-C", repo, "pull", "--ff-only", "origin", branch}, "git pull")
	if err != nil {
		return err
	}
	if code != 0 {
		return fail("git pull --ff-only falló; no se modificó la instalación.", 4)
	}
	script, err := requireInstallScript(repo)
	if err != nil {
		return err
	}
	fmt.Printf("Ejecutando %s...\n", script)
	code, err = runInherit([]string{bashBin(), script}, "install.sh")
	if err != nil {
		return err
	}
	if code != 0 {
		if code < 1 {
			code = 1
		}
		return fail(fmt.Sprintf("El instalador falló con código %d.", code), code)
	}
	if systemctlBin() == "" {
		fmt.Println("systemd no disponible; reinicia la shell manualmente si hace falta.")
	} else {
		ok, message, _ := runSystemctlAction("restart")
		if ok {
			fmt.Printf("%s reiniciado.\n", serviceName)
			if message != "" {
				fmt.Println(message)
			}
		} else {
			fmt.Fprintf(os.Stderr, "Aviso: no se pudo reiniciar %s: %s\n", serviceName, message)
		}
	}
	fmt.Println("Actualización completada.")
	return nil
}

func cmdService(action string, args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Printf("Uso: caparazon %s\n", action)
			return nil
		}
		return fail(fmt.Sprintf("Opción desconocida para %s: %s", action, arg), 2)
	}
	type mapping struct {
		action string
		label  string
	}
	mapped := map[string]mapping{
		"restart": {"restart", "reiniciada"},
		"reload":  {"restart", "recargada (reinicio)"},
		"start":   {"start", "arrancada"},
		"stop":    {"stop", "detenida"},
		"quit":    {"stop", "detenida"},
	}[action]
	ok, message, code := runSystemctlAction(mapped.action)
	if !ok {
		detail := ""
		if message != "" {
			detail = ": " + message
		}
		return fail(fmt.Sprintf("No se pudo ejecutar systemctl --user %s %s%s", mapped.action, serviceName, detail), code)
	}
	if message != "" {
		fmt.Println(message)
	}
	fmt.Printf("Caparazón Shell %s.\n", mapped.label)
	return nil
}

func tailLog(logFile string, lines int, follow bool) (int, error) {
	if follow {
		if tail := findBinary("tail"); tail != "" {
			code, err := runInherit([]string{tail, "-n", fmt.Sprint(lines), "-f", logFile}, "tail")
			if err == nil {
				return code, nil
			}
		}
		fmt.Fprintln(os.Stderr, "Aviso: seguimiento en vivo no disponible sin tail; mostrando el final del registro.")
	}
	raw, err := os.ReadFile(logFile)
	if err != nil {
		return 1, fail(fmt.Sprintf("No se pudo leer el registro %s: %v", logFile, err), 1)
	}
	content := strings.Split(strings.TrimSuffix(string(raw), "\n"), "\n")
	if len(content) == 1 && content[0] == "" {
		content = nil
	}
	selected := content
	if lines > 0 && len(content) > lines {
		selected = content[len(content)-lines:]
	}
	if len(selected) > 0 {
		fmt.Print(strings.Join(selected, "\n") + "\n")
	}
	return 0, nil
}

func cmdLogs(args []string) error {
	lines := 100
	follow := false
	index := 0
	for index < len(args) {
		arg := args[index]
		switch {
		case arg == "-h" || arg == "--help":
			fmt.Println("Uso: caparazon logs [--lines N] [--follow]")
			return nil
		case arg == "--follow" || arg == "-f":
			follow = true
			index++
			continue
		}
		raw := ""
		if strings.HasPrefix(arg, "--lines=") {
			raw = strings.TrimPrefix(arg, "--lines=")
			index++
		} else if arg == "--lines" || arg == "-n" {
			if index+1 >= len(args) {
				return fail("Falta el número de líneas para --lines.", 2)
			}
			raw = args[index+1]
			index += 2
		} else {
			return fail(fmt.Sprintf("Opción desconocida para logs: %s", arg), 2)
		}
		var value int
		if _, err := fmt.Sscanf(raw, "%d", &value); err != nil || fmt.Sprint(value) != strings.TrimSpace(raw) {
			return fail(fmt.Sprintf("Número de líneas inválido: %q", raw), 2)
		}
		if value <= 0 {
			return fail("El número de líneas debe ser mayor que cero.", 2)
		}
		lines = value
	}
	journalctl := findBinary("journalctl")
	logFile := filepath.Join(cacheDir(), "update.log")
	if journalctl != "" {
		command := []string{journalctl, "--user", "-u", serviceName, "-n", fmt.Sprint(lines), "--no-pager"}
		if follow {
			command = append(command, "-f")
		}
		if follow {
			code, err := runInherit(command, "journalctl")
			if err != nil {
				return err
			}
			if code != 0 {
				return &cliError{code: code}
			}
			return nil
		}
		res := kdeutil.RunTimeout(15*time.Second, command[0], command[1:]...)
		if res.Code == 0 && res.Err == nil {
			fmt.Print(res.Stdout)
			if res.Stderr != "" {
				fmt.Fprint(os.Stderr, res.Stderr)
			}
			return nil
		}
		if fileExists(logFile) {
			detail := "journalctl falló"
			if res.Err != nil {
				detail = "journalctl no disponible"
			}
			fmt.Fprintf(os.Stderr, "Aviso: %s; mostrando %s.\n", detail, logFile)
			code, err := tailLog(logFile, lines, follow)
			if err != nil {
				return err
			}
			if code != 0 {
				return &cliError{code: code}
			}
			return nil
		}
		if res.Err == nil {
			if res.Stderr != "" {
				fmt.Fprint(os.Stderr, res.Stderr)
			}
			if res.Code > 0 {
				return &cliError{code: res.Code}
			}
			return &cliError{code: 1}
		}
		return fail("No se pudo ejecutar journalctl ni leer el log de respaldo.", 1)
	}
	if fileExists(logFile) {
		fmt.Fprintf(os.Stderr, "journalctl no disponible; mostrando %s.\n", logFile)
		code, err := tailLog(logFile, lines, follow)
		if err != nil {
			return err
		}
		if code != 0 {
			return &cliError{code: code}
		}
		return nil
	}
	return fail(fmt.Sprintf("No se pudo leer el registro: journalctl no está disponible y no existe %s.", logFile), 1)
}

func cmdRepair(args []string) error {
	var candidates []string
	if shell := detectShell(); shell != "" {
		candidates = append(candidates, filepath.Join(shell, "scripts", "caparazon-repair"))
	}
	if repo := detectRepo(); repo != "" {
		candidates = append(candidates, filepath.Join(repo, "scripts", "caparazon-repair"))
	}
	script := ""
	for _, candidate := range candidates {
		if fileExists(candidate) {
			script = candidate
			break
		}
	}
	if script == "" {
		return fail("No se encontró scripts/caparazon-repair ni en la shell instalada ni en el repositorio.", 1)
	}
	code, err := runInherit(append([]string{bashBin(), script}, args...), "caparazon-repair")
	if err != nil {
		return err
	}
	if code != 0 {
		return &cliError{code: code}
	}
	return nil
}

// --- IPC, menús y compositor ------------------------------------------------

func findIpcWrapper() string {
	return kdeutil.FindAny("caparazon-shell-ipc")
}

func runIpcCommand(ipcArgs []string) error {
	wrapper := findIpcWrapper()
	if wrapper != "" {
		code, err := runInherit(append([]string{wrapper}, ipcArgs...), "caparazon-shell-ipc")
		if err != nil {
			return err
		}
		if code != 0 {
			return &cliError{code: code}
		}
		return nil
	}
	shell := detectShell()
	if shell == "" {
		return fail("No se encontró caparazon-shell-ipc ni la shell de Caparazón. Instala Caparazón Shell o revisa tu configuración.", 1)
	}
	quickshell := findBinary("quickshell")
	if quickshell == "" {
		return fail("No se encontró quickshell en el PATH y no hay caparazon-shell-ipc.", 1)
	}
	command := []string{quickshell, "-p", shell, "ipc", "call"}
	command = append(command, ipcArgs...)
	code, err := runInherit(command, "quickshell ipc")
	if err != nil {
		return err
	}
	if code != 0 {
		return &cliError{code: code}
	}
	return nil
}

func normalizeAction(value string) string {
	aliases := map[string]string{"alternar": "toggle", "abrir": "open", "cerrar": "close"}
	if mapped, ok := aliases[value]; ok {
		return mapped
	}
	return value
}

func cmdMenu(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon menu [toggle|open|close]")
			return nil
		}
	}
	if len(args) > 1 {
		return fail("Uso: caparazon menu [toggle|open|close]", 2)
	}
	action := "toggle"
	if len(args) == 1 {
		action = normalizeAction(strings.ToLower(strings.TrimSpace(args[0])))
	}
	if action != "toggle" && action != "open" && action != "close" {
		return fail(fmt.Sprintf("Acción inválida para menu: %q. Usa toggle, open o close.", args[0]), 2)
	}
	return runIpcCommand([]string{"menu", action})
}

func cmdPower(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon power [toggle|open|close]")
			return nil
		}
	}
	if len(args) > 1 {
		return fail("Uso: caparazon power [toggle|open|close]", 2)
	}
	action := "toggle"
	if len(args) == 1 {
		action = normalizeAction(strings.ToLower(strings.TrimSpace(args[0])))
	}
	if action != "toggle" && action != "open" && action != "close" {
		return fail(fmt.Sprintf("Acción inválida para power: %q. Usa toggle, open o close.", args[0]), 2)
	}
	return runIpcCommand([]string{"power", action})
}

var panelCategories = []string{"rapidas", "barra-dock", "calendario", "musica", "fondos", "sistema", "escritorio", "configs"}

const defaultPanelCategory = "calendario"

func cmdPanel(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Printf("Uso: caparazon panel [categoría|open [categoría]|toggle|close]\nCategorías: %s\n", strings.Join(panelCategories, ", "))
			return nil
		}
	}
	if len(args) > 2 {
		return fail("Uso: caparazon panel [categoría|open [categoría]|toggle|close]", 2)
	}
	if len(args) == 0 {
		return runIpcCommand([]string{"menu2", "open", defaultPanelCategory})
	}
	first := strings.ToLower(strings.TrimSpace(args[0]))
	if first == "toggle" || first == "alternar" {
		if len(args) != 1 {
			return fail("Uso: caparazon panel toggle", 2)
		}
		return runIpcCommand([]string{"menu2", "toggle"})
	}
	if first == "close" || first == "cerrar" {
		if len(args) != 1 {
			return fail("Uso: caparazon panel close", 2)
		}
		return runIpcCommand([]string{"menu2", "close"})
	}
	category := ""
	if first == "open" || first == "abrir" {
		if len(args) == 2 {
			category = strings.ToLower(strings.TrimSpace(args[1]))
		} else {
			category = defaultPanelCategory
		}
	} else {
		if len(args) == 2 {
			return fail("Uso: caparazon panel [categoría|open [categoría]|toggle|close]", 2)
		}
		category = first
	}
	if !containsString(panelCategories, category) {
		return fail(fmt.Sprintf("Categoría inválida para panel: %q. Válidas: %s", category, strings.Join(panelCategories, ", ")), 2)
	}
	return runIpcCommand([]string{"menu2", "open", category})
}

func containsString(list []string, value string) bool {
	for _, item := range list {
		if item == value {
			return true
		}
	}
	return false
}

func cmdIpc(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon ipc <args...>   (se pasan a caparazon-shell-ipc)")
			return nil
		}
	}
	wrapper := findIpcWrapper()
	if wrapper == "" {
		return fail("No se encontró caparazon-shell-ipc en el PATH ni en ~/.local/bin.", 1)
	}
	code, err := runInherit(append([]string{wrapper}, args...), "caparazon-shell-ipc")
	if err != nil {
		return err
	}
	if code != 0 {
		return &cliError{code: code}
	}
	return nil
}

func cmdWm(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon wm <args...>   (se pasan a caparazon-wm)")
			return nil
		}
	}
	command := findWMCommand()
	if len(command) == 0 {
		return fail("No se encontró caparazon-wm en el PATH ni en ~/.local/bin.", 1)
	}
	code, err := runInherit(append(command, args...), "caparazon-wm")
	if err != nil {
		return err
	}
	if code != 0 {
		return &cliError{code: code}
	}
	return nil
}

// --- check-update -----------------------------------------------------------

var availableRe = regexp.MustCompile(`^available\s+(\d+)\s+(clean|dirty)$`)

func readableUpdateState(raw, repo, branch string) string {
	line := ""
	trimmed := strings.TrimSpace(raw)
	if trimmed != "" {
		lines := strings.Split(trimmed, "\n")
		line = strings.TrimSpace(lines[len(lines)-1])
	}
	switch line {
	case "uptodate":
		return "Caparazón Shell está al día. (uptodate)"
	case "offline":
		return "No se pudo comprobar el remoto (sin red o sin acceso a origin). (offline)"
	case "norepo":
		target := repo
		if target == "" {
			target = "(sin configurar)"
		}
		return fmt.Sprintf("No hay un repositorio git válido en %s. (norepo)", target)
	}
	if match := availableRe.FindStringSubmatch(line); match != nil {
		count, state := match[1], match[2]
		if state == "clean" {
			return fmt.Sprintf("Hay %s actualización(es) disponible(s) en la rama %s. Ejecuta «caparazon update» para aplicarla(s). (%s)", count, branch, line)
		}
		target := repo
		if target == "" {
			target = "(configurado)"
		}
		return fmt.Sprintf("Hay %s actualización(es) disponible(s), pero el repositorio %s tiene cambios locales; no se aplicará automáticamente. (%s)", count, target, line)
	}
	if line != "" {
		return "Estado de actualización: " + line
	}
	return "No se pudo determinar el estado de actualización."
}

func cmdCheckUpdate(args []string) error {
	for _, arg := range args {
		if arg == "-h" || arg == "--help" {
			fmt.Println("Uso: caparazon check-update")
			return nil
		}
		return fail(fmt.Sprintf("Opción desconocida para check-update: %s", arg), 2)
	}
	conf, err := readUpdateConf()
	if err != nil {
		fmt.Fprintf(os.Stderr, "No se pudo leer update.conf: %v\n", err)
		return &cliError{code: 1}
	}
	repo := ""
	branch := "main"
	if conf != nil {
		if value, ok := conf["repo"].(string); ok {
			repo = strings.TrimSpace(value)
		}
		if value, ok := conf["branch"].(string); ok && strings.TrimSpace(value) != "" {
			branch = strings.TrimSpace(value)
		}
	}
	script := kdeutil.FindAny("caparazon-update-check.sh")
	if script != "" {
		res := kdeutil.RunTimeout(30*time.Second, script, repo, branch)
		if res.Code == 0 {
			fmt.Println(readableUpdateState(res.Stdout, repo, branch))
			return nil
		}
		detail := strings.TrimSpace(res.Stderr)
		if detail == "" {
			detail = fmt.Sprintf("código %d", res.Code)
		}
		fmt.Fprintf(os.Stderr, "No se pudo comprobar la actualización: %s\n", detail)
		code := res.Code
		if code <= 0 {
			code = 1
		}
		return &cliError{code: code}
	}
	if conf == nil {
		fmt.Println("No se encontró caparazon-update-check.sh ni update.conf; no se puede comprobar si hay actualizaciones. Instala Caparazón Shell con ./install.sh o ejecuta desde el repositorio.")
		return nil
	}
	if repo == "" {
		fmt.Println("No hay repositorio configurado en update.conf y caparazon-update-check.sh no está instalado.")
		return nil
	}
	repoPath := expandAbsolute(repo)
	if !dirExists(repoPath) {
		fmt.Printf("El repositorio configurado no existe: %s.\n", repoPath)
		return nil
	}
	fmt.Printf("No se encontró caparazon-update-check.sh; no se pudo consultar el remoto. Repositorio configurado: %s (rama %s). Puedes usar «caparazon update» o reinstalar con ./install.sh.\n", repoPath, branch)
	return nil
}

var _ = json.Marshal
