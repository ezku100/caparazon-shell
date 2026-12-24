package main

import (
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

const (
	lockScreenConfigName       = "kscreenlockerrc"
	lockScreenGreeterSection   = "Greeter"
	lockScreenWallpaperSection = "Greeter][Wallpaper][org.kde.image][General"
)

// lockScreenPlan describe la imagen que usará kscreenlocker para que la
// pantalla de bloqueo muestre el mismo fondo que la shell.
type lockScreenPlan struct {
	imageURL string
	animated bool
	fillMode int
}

func buildLockScreenPlan(req *request) *lockScreenPlan {
	if req == nil {
		return nil
	}
	source := req.sourcePath
	if source == "" {
		source = req.path
	}
	if source == "" {
		return nil
	}

	// Para imágenes y GIF se usa el archivo original, igual que la capa QML.
	// Para vídeo el greeter de Plasma no reproduce vídeo: se usa el primer
	// fotograma extraído como respaldo fijo.
	kind := kindFor(source)
	imagePath := source
	animated := kind == "animated"
	if kind == "video" || !isRegularFile(imagePath) {
		imagePath = req.path
		animated = false
	}
	if imagePath == "" || !isRegularFile(imagePath) {
		return nil
	}
	if abs, err := filepath.Abs(imagePath); err == nil {
		imagePath = abs
	}
	imageURL := (&url.URL{Scheme: "file", Path: imagePath}).String()
	return &lockScreenPlan{
		imageURL: imageURL,
		animated: animated,
		fillMode: req.fillMode,
	}
}

// applyLockScreenConfig actualiza solo las claves del fondo de kscreenlocker,
// conservando el resto de secciones y permisos del archivo.
func applyLockScreenConfig(configHome string, plan *lockScreenPlan) error {
	if plan == nil {
		return nil
	}
	path := filepath.Join(configHome, lockScreenConfigName)
	raw, err := os.ReadFile(path)
	if err != nil && !os.IsNotExist(err) {
		return err
	}
	mode := os.FileMode(0o600)
	if info, statErr := os.Stat(path); statErr == nil {
		mode = info.Mode().Perm()
	}

	text := strings.TrimSuffix(string(raw), "\n")
	var lines []string
	if text != "" {
		lines = strings.Split(text, "\n")
	}
	forceAnimation := "false"
	if plan.animated {
		forceAnimation = "true"
	}
	updates := []struct {
		section string
		key     string
		value   string
	}{
		{lockScreenGreeterSection, "WallpaperPlugin", imagePluginID},
		{lockScreenWallpaperSection, "Image", plan.imageURL},
		{lockScreenWallpaperSection, "FillMode", strconv.Itoa(plan.fillMode)},
		{lockScreenWallpaperSection, "ForceImageAnimation", forceAnimation},
	}
	for _, update := range updates {
		lines = setINIValue(lines, update.section, update.key, update.value)
	}
	payload := []byte(strings.Join(lines, "\n") + "\n")
	return kdeutil.AtomicWrite(path, payload, mode)
}

func setINIValue(lines []string, section string, key string, value string) []string {
	sectionIndex := -1
	for i, line := range lines {
		stripped := strings.TrimSpace(line)
		if strings.HasPrefix(stripped, "[") && strings.HasSuffix(stripped, "]") {
			if strings.EqualFold(strings.TrimSpace(stripped[1:len(stripped)-1]), section) {
				sectionIndex = i
				break
			}
		}
	}
	if sectionIndex < 0 {
		if len(lines) > 0 && strings.TrimSpace(lines[len(lines)-1]) != "" {
			lines = append(lines, "")
		}
		lines = append(lines, "["+section+"]")
		sectionIndex = len(lines) - 1
	}
	for i := sectionIndex + 1; i < len(lines); i++ {
		stripped := strings.TrimSpace(lines[i])
		if strings.HasPrefix(stripped, "[") && strings.HasSuffix(stripped, "]") {
			break
		}
		if name, _, found := strings.Cut(stripped, "="); found {
			if strings.EqualFold(strings.TrimSpace(name), key) {
				lines[i] = key + "=" + value
				return lines
			}
		}
	}
	insertAt := sectionIndex + 1
	lines = append(lines, "")
	copy(lines[insertAt+1:], lines[insertAt:])
	lines[insertAt] = key + "=" + value
	return lines
}
