package main

import (
	"bytes"
	"context"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

func joinPath(parts ...string) string {
	return filepath.Join(parts...)
}

func expandUser(value string) string {
	if value == "~" {
		return envHomeFromProcess()
	}
	if strings.HasPrefix(value, "~/") {
		return filepath.Join(envHomeFromProcess(), value[2:])
	}
	return value
}

func envHomeFromProcess() string {
	if home := os.Getenv("HOME"); home != "" {
		return home
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "."
	}
	return home
}

func envHome(env map[string]string) string {
	if home := env["HOME"]; home != "" {
		return expandUser(home)
	}
	return expandUser(envHomeFromProcess())
}

func envDataHome(env map[string]string) string {
	value := strings.TrimSpace(env["XDG_DATA_HOME"])
	if value != "" {
		return expandUser(value)
	}
	return filepath.Join(envHome(env), ".local", "share")
}

func envConfigHome(env map[string]string) string {
	value := strings.TrimSpace(env["XDG_CONFIG_HOME"])
	if value != "" {
		return expandUser(value)
	}
	return filepath.Join(envHome(env), ".config")
}

func envCacheHomes(env map[string]string) []string {
	var result []string
	value := strings.TrimSpace(env["XDG_CACHE_HOME"])
	if value != "" {
		result = append(result, expandUser(value))
	}
	result = append(result, filepath.Join(envHome(env), ".cache"))
	unique := make([]string, 0, len(result))
	for _, path := range result {
		seen := false
		for _, existing := range unique {
			if existing == path {
				seen = true
				break
			}
		}
		if !seen {
			unique = append(unique, path)
		}
	}
	return unique
}

func noExternalCommands(env map[string]string) bool {
	value := strings.ToLower(strings.TrimSpace(env["CAPARAZON_NO_SYSTEMCTL"]))
	switch value {
	case "1", "true", "yes", "on":
		return true
	default:
		return false
	}
}

func writeAtomicText(path, content string, mode *os.FileMode) error {
	parent := filepath.Dir(path)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	var existingMode *os.FileMode
	if info, err := os.Stat(path); err == nil {
		value := info.Mode().Perm()
		existingMode = &value
	} else if !os.IsNotExist(err) {
		existingMode = nil
	}
	tempFile, err := os.CreateTemp(parent, "."+filepath.Base(path)+".*.tmp")
	if err != nil {
		return err
	}
	tempPath := tempFile.Name()
	success := false
	defer func() {
		if !success {
			_ = tempFile.Close()
			_ = os.Remove(tempPath)
		}
	}()
	if _, err := tempFile.WriteString(content); err != nil {
		return err
	}
	if err := tempFile.Sync(); err != nil {
		return err
	}
	if err := tempFile.Close(); err != nil {
		return err
	}
	var finalMode os.FileMode = 0o644
	if mode != nil {
		finalMode = *mode
	} else if existingMode != nil {
		finalMode = *existingMode
	}
	if err := os.Chmod(tempPath, finalMode); err != nil {
		return err
	}
	if err := os.Rename(tempPath, path); err != nil {
		return err
	}
	success = true
	return nil
}

func pythonSplitLines(text string) []string {
	if text == "" {
		return nil
	}
	normalized := strings.ReplaceAll(text, "\r\n", "\n")
	normalized = strings.ReplaceAll(normalized, "\r", "\n")
	lines := strings.Split(normalized, "\n")
	if len(lines) > 0 && lines[len(lines)-1] == "" {
		lines = lines[:len(lines)-1]
	}
	return lines
}

func mergeKconfigText(existing string, updates *kconfigDoc) string {
	pending := make(map[string]*kconfigSection, len(updates.Sections))
	var pendingOrder []string
	for _, section := range updates.Sections {
		if _, seen := pending[section.Name]; !seen {
			pendingOrder = append(pendingOrder, section.Name)
		}
		copied := section.clone()
		pending[section.Name] = copied
	}

	output := make([]string, 0)
	lines := pythonSplitLines(existing)
	var currentSection *string
	seenSections := make(map[string]bool)

	flushSection := func(section *string) {
		if section == nil {
			return
		}
		name := *section
		pendingSection, ok := pending[name]
		if !ok {
			return
		}
		for _, entry := range pendingSection.Values {
			output = append(output, entry.Key+"="+entry.Value)
		}
		delete(pending, name)
	}

	for _, line := range lines {
		stripped := strings.TrimSpace(line)
		if strings.HasPrefix(stripped, "[") && strings.HasSuffix(stripped, "]") {
			flushSection(currentSection)
			name := stripped[1 : len(stripped)-1]
			currentSection = &name
			seenSections[name] = true
			output = append(output, line)
			continue
		}
		if currentSection != nil {
			name := *currentSection
			if pendingSection, ok := pending[name]; ok && strings.Contains(line, "=") && !strings.HasPrefix(stripped, "#") {
				parts := strings.SplitN(line, "=", 2)
				key := strings.TrimSpace(parts[0])
				for index, entry := range pendingSection.Values {
					if entry.Key == key {
						output = append(output, key+"="+entry.Value)
						pendingSection.Values = append(pendingSection.Values[:index], pendingSection.Values[index+1:]...)
						goto nextLine
					}
				}
			}
		}
		output = append(output, line)
	nextLine:
	}
	flushSection(currentSection)

	for _, sectionName := range pendingOrder {
		pendingSection, ok := pending[sectionName]
		if !ok || len(pendingSection.Values) == 0 {
			continue
		}
		start := -1
		for index, line := range output {
			if line == "["+sectionName+"]" {
				start = index
				break
			}
		}
		if start < 0 {
			continue
		}
		end := len(output)
		for index := start + 1; index < len(output); index++ {
			candidate := strings.TrimSpace(output[index])
			if strings.HasPrefix(candidate, "[") && strings.HasSuffix(candidate, "]") {
				end = index
				break
			}
		}
		insertAt := end
		for insertAt > start+1 && output[insertAt-1] == "" {
			insertAt--
		}
		additions := make([]string, 0, len(pendingSection.Values))
		for _, entry := range pendingSection.Values {
			additions = append(additions, entry.Key+"="+entry.Value)
		}
		tail := append([]string{}, output[insertAt:]...)
		output = append(output[:insertAt], additions...)
		output = append(output, tail...)
		delete(pending, sectionName)
	}

	for len(output) > 0 && output[len(output)-1] == "" {
		output = output[:len(output)-1]
	}

	for _, sectionName := range pendingOrder {
		pendingSection, ok := pending[sectionName]
		if !ok || len(pendingSection.Values) == 0 {
			continue
		}
		if len(output) > 0 {
			output = append(output, "")
		}
		output = append(output, "["+sectionName+"]")
		for _, entry := range pendingSection.Values {
			output = append(output, entry.Key+"="+entry.Value)
		}
	}

	joined := strings.Join(output, "\n")
	joined = strings.TrimRight(joined, "\n")
	return joined + "\n"
}

func kconfigLookup(text, section, key string) (string, bool) {
	var current *string
	found := ""
	hasFound := false
	for _, raw := range pythonSplitLines(text) {
		line := strings.TrimSpace(raw)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			name := line[1 : len(line)-1]
			current = &name
			continue
		}
		if current != nil && *current == section && strings.Contains(line, "=") {
			parts := strings.SplitN(line, "=", 2)
			if strings.TrimSpace(parts[0]) == key {
				found = strings.TrimSpace(parts[1])
				hasFound = true
			}
		}
	}
	return found, hasFound
}

func syncKdeglobalsColors(configHome string, palette map[string]string) (string, error) {
	path := filepath.Join(configHome, "kdeglobals")
	info, err := os.Stat(path)
	if err != nil || info.IsDir() {
		return "", nil
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return "", nil
	}
	existing := string(data)
	if scheme, ok := kconfigLookup(existing, "General", "ColorScheme"); !ok || scheme != "Caparazón" {
		return "", nil
	}
	updates := buildColorSections(palette, "Caparazón", "Caparazón")
	merged := mergeKconfigText(existing, updates)
	if merged != existing {
		if err := writeAtomicText(path, merged, nil); err != nil {
			return "", err
		}
	}
	return path, nil
}

func applyConfigFiles(configHome string, palette map[string]string, variant string, choices map[string]string) ([]string, error) {
	info := variants[variant]
	scheme := info.Scheme
	lfID := info.LookAndFeel
	kdeglobalsSections := buildColorSections(palette, scheme, info.Display)
	kde := kdeglobalsSections.section("KDE")
	if kde == nil {
		kde = kdeglobalsSections.ensureSection("KDE")
	}
	kde.set("widgetStyle", "Breeze")
	kdeglobalsSections.Sections = append(kdeglobalsSections.Sections,
		kconfigSection{Name: "Icons", Values: []kv{{Key: "Theme", Value: choices["icon"]}}},
		kconfigSection{Name: "Sounds", Values: []kv{{Key: "Theme", Value: choices["sound"]}}},
	)

	type fileUpdate struct {
		name     string
		sections *kconfigDoc
	}
	plasma := &kconfigDoc{Sections: []kconfigSection{
		{Name: "Theme", Values: []kv{{Key: "name", Value: info.PlasmaTheme}}},
	}}
	kwin := &kconfigDoc{Sections: []kconfigSection{
		{Name: "org.kde.kdecoration2", Values: []kv{
			{Key: "library", Value: decorationLibrary},
			{Key: "theme", Value: decorationKeyPrefix + info.Decoration},
		}},
	}}
	kcminput := &kconfigDoc{Sections: []kconfigSection{
		{Name: "Mouse", Values: []kv{
			{Key: "cursorTheme", Value: choices["cursor"]},
			{Key: "cursorSize", Value: "24"},
		}},
	}}
	ksplash := &kconfigDoc{Sections: []kconfigSection{
		{Name: "KSplash", Values: []kv{
			{Key: "Engine", Value: "KSplashQML"},
			{Key: "Theme", Value: lfID},
		}},
	}}
	updates := []fileUpdate{
		{"kdeglobals", kdeglobalsSections},
		{"plasmarc", plasma},
		{"kwinrc", kwin},
		{"kcminputrc", kcminput},
		{"ksplashrc", ksplash},
	}

	written := make([]string, 0, len(updates))
	for _, update := range updates {
		target := filepath.Join(configHome, update.name)
		existing := ""
		if info, err := os.Stat(target); err == nil && !info.IsDir() {
			if data, err := os.ReadFile(target); err == nil {
				existing = string(data)
			}
		}
		merged := mergeKconfigText(existing, update.sections)
		if err := writeAtomicText(target, merged, nil); err != nil {
			return written, err
		}
		written = append(written, target)
	}
	return written, nil
}

func buildExternalCommands(variant string, choices map[string]string) [][]string {
	info := variants[variant]
	lfID := info.LookAndFeel
	scheme := info.Scheme
	var commands [][]string

	if _, err := exec.LookPath("plasma-apply-lookandfeel"); err == nil {
		commands = append(commands, []string{"plasma-apply-lookandfeel", "--apply", lfID})
	}
	if _, err := exec.LookPath("plasma-apply-colorscheme"); err == nil {
		commands = append(commands, []string{"plasma-apply-colorscheme", scheme})
	}
	if _, err := exec.LookPath("kwriteconfig6"); err == nil {
		keys := [][4]string{
			{"kdeglobals", "General", "ColorScheme", scheme},
			{"kdeglobals", "KDE", "widgetStyle", "Breeze"},
			{"kdeglobals", "Icons", "Theme", choices["icon"]},
			{"kdeglobals", "Sounds", "Theme", choices["sound"]},
			{"plasmarc", "Theme", "name", info.PlasmaTheme},
			{"kwinrc", "org.kde.kdecoration2", "library", decorationLibrary},
			{"kwinrc", "org.kde.kdecoration2", "theme", decorationKeyPrefix + info.Decoration},
			{"kcminputrc", "Mouse", "cursorTheme", choices["cursor"]},
			{"kcminputrc", "Mouse", "cursorSize", "24"},
			{"ksplashrc", "KSplash", "Engine", "KSplashQML"},
			{"ksplashrc", "KSplash", "Theme", lfID},
		}
		for _, key := range keys {
			commands = append(commands, []string{
				"kwriteconfig6",
				"--file", key[0],
				"--group", key[1],
				"--key", key[2],
				"--type", "string",
				key[3],
			})
		}
	}
	return commands
}

func runExternalCommands(variant string, choices map[string]string) [][]string {
	commands := buildExternalCommands(variant, choices)
	executed := make([][]string, 0, len(commands))
	for _, command := range commands {
		ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
		cmd := exec.CommandContext(ctx, command[0], command[1:]...)
		var stdout, stderr bytes.Buffer
		cmd.Stdout = &stdout
		cmd.Stderr = &stderr
		err := cmd.Run()
		cancel()
		if err != nil {
			var exitErr *exec.ExitError
			if !errors.As(err, &exitErr) {
				printWarning("kde-theme-sync: aviso: no se pudo ejecutar %s: %v", strings.Join(command, " "), err)
				continue
			}
		}
		executed = append(executed, command)
		if err != nil {
			var exitErr *exec.ExitError
			code := -1
			if errors.As(err, &exitErr) {
				code = exitErr.ExitCode()
			}
			detail := strings.TrimSpace(stderr.String())
			if detail == "" {
				detail = strings.TrimSpace(stdout.String())
			}
			message := "kde-theme-sync: aviso: " + strings.Join(command, " ") + " terminó con código " + itoa(code)
			if detail != "" {
				message += ": " + detail
			}
			printWarning("%s", message)
		}
	}
	return executed
}

func itoa(value int) string {
	if value == 0 {
		return "0"
	}
	negative := value < 0
	if negative {
		value = -value
	}
	var digits []byte
	for value > 0 {
		digits = append([]byte{byte('0' + value%10)}, digits...)
		value /= 10
	}
	if negative {
		return "-" + string(digits)
	}
	return string(digits)
}
