package wallpaper

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

const (
	maxWallpapers  = 500
	maxSourceBytes = 512 * 1024 * 1024
	ffmpegTimeout  = 25 * time.Second
	matugenTimeout = 30 * time.Second
)

var extensionKinds = map[string]string{
	".jpg":  "image",
	".jpeg": "image",
	".png":  "image",
	".webp": "image",
	".bmp":  "image",
	".tif":  "image",
	".tiff": "image",
	".svg":  "image",
	".avif": "image",
	".gif":  "animated",
	".mp4":  "video",
	".webm": "video",
	".mov":  "video",
	".avi":  "video",
	".mkv":  "video",
	".m4v":  "video",
}

var schemePattern = regexp.MustCompile(`^[a-z][a-z0-9-]*$`)

type wallpaperEntry struct {
	Path   string `json:"path"`
	Name   string `json:"name"`
	Kind   string `json:"kind"`
	Thumb  string `json:"thumb"`
	Folder string `json:"folder"`
}

type scanResponse struct {
	Wallpapers []wallpaperEntry `json:"wallpapers"`
	Folders    []string         `json:"folders"`
}

type FrameResult struct {
	Ok     bool   `json:"ok"`
	Source string `json:"source"`
	Path   string `json:"path"`
	Kind   string `json:"kind"`
	Cached bool   `json:"cached"`
}

type extractResponse struct {
	Ok      bool     `json:"ok"`
	Source  string   `json:"source"`
	Scheme  string   `json:"scheme"`
	Palette Palette  `json:"palette"`
	Files   []string `json:"files"`
}

type fileMeta struct {
	Source  string `json:"source"`
	MtimeNs int64  `json:"mtime_ns"`
	Size    int64  `json:"size"`
}

type frameMeta struct {
	Source  string `json:"source"`
	MtimeNs int64  `json:"mtime_ns"`
	Size    int64  `json:"size"`
	Frame   string `json:"frame"`
}

func defaultScanDirs() []string {
	home, err := os.UserHomeDir()
	if err != nil || home == "" {
		home = "."
	}
	return []string{
		filepath.Join(home, "Pictures", "Wallpapers"),
		filepath.Join(home, "Pictures"),
		filepath.Join(home, ".local", "share", "wallpapers"),
	}
}

func collectScanDirs(rawDirs []string) []string {
	candidates := defaultScanDirs()
	if len(rawDirs) > 0 {
		candidates = make([]string, 0, len(rawDirs))
		for _, item := range rawDirs {
			candidates = append(candidates, ExpandUser(item))
		}
	}
	folders := []string{}
	seen := map[string]bool{}
	for _, candidate := range candidates {
		if !isDir(candidate) {
			continue
		}
		real, err := filepath.EvalSymlinks(candidate)
		if err != nil {
			continue
		}
		if abs, err := filepath.Abs(real); err == nil {
			real = abs
		}
		if seen[real] {
			continue
		}
		seen[real] = true
		abs := candidate
		if value, err := filepath.Abs(candidate); err == nil {
			abs = value
		}
		folders = append(folders, abs)
	}
	return folders
}

func thumbnailCacheValid(metaPath, thumbPath, source string, mtimeNs, size int64) bool {
	if !isFile(thumbPath) {
		return false
	}
	raw, err := os.ReadFile(metaPath)
	if err != nil {
		return false
	}
	var meta fileMeta
	if err := json.Unmarshal(raw, &meta); err != nil {
		return false
	}
	return meta.Source == source && meta.MtimeNs == mtimeNs && meta.Size == size
}

func generateThumbnail(source, cache, ffmpeg string) string {
	if ffmpeg == "" {
		return ""
	}
	info, err := os.Stat(source)
	if err != nil {
		return ""
	}
	key := sha1Hex(realPath(source))
	thumbsDir := filepath.Join(cache, "wallpapers", "thumbs")
	target := filepath.Join(thumbsDir, key+".jpg")
	meta := filepath.Join(thumbsDir, key+".json")
	mtimeNs := info.ModTime().UnixNano()
	size := info.Size()
	if thumbnailCacheValid(meta, target, source, mtimeNs, size) {
		return target
	}
	if err := os.MkdirAll(thumbsDir, 0o755); err != nil {
		return ""
	}
	generated := false
	for _, withSeek := range []bool{true, false} {
		command := []string{ffmpeg, "-y"}
		if withSeek {
			command = append(command, "-ss", "1")
		}
		command = append(command,
			"-i", source,
			"-frames:v", "1",
			"-vf", "scale=320:-1",
			"-q:v", "4",
			target,
		)
		result := runCommand(command, ffmpegTimeout)
		if result == nil || result.returncode != 0 {
			_ = os.Remove(target)
			continue
		}
		if !isFile(target) {
			continue
		}
		generated = true
		break
	}
	if !generated {
		_ = os.Remove(target)
		_ = os.Remove(meta)
		return ""
	}
	_ = AtomicWriteJSON(meta, fileMeta{Source: source, MtimeNs: mtimeNs, Size: size})
	return target
}

type scanState struct {
	cache      string
	ffmpeg     string
	wallpapers []wallpaperEntry
	seenFiles  map[string]bool
}

func (state *scanState) walk(root string, folder string) {
	if len(state.wallpapers) >= maxWallpapers {
		return
	}
	entries, err := os.ReadDir(folder)
	if err != nil {
		return
	}
	// ReadDir ya devuelve orden alfabético por nombre.
	dirs := []os.DirEntry{}
	for _, entry := range entries {
		name := entry.Name()
		if strings.HasPrefix(name, ".") {
			continue
		}
		if entry.Type()&os.ModeSymlink != 0 {
			continue
		}
		full := filepath.Join(folder, name)
		if entry.IsDir() {
			dirs = append(dirs, entry)
			continue
		}
		if len(state.wallpapers) >= maxWallpapers {
			break
		}
		kind, ok := extensionKinds[strings.ToLower(pythonSuffix(name))]
		if !ok {
			continue
		}
		info, err := os.Stat(full)
		if err != nil || !info.Mode().IsRegular() {
			continue
		}
		real := realPath(full)
		if state.seenFiles[real] {
			continue
		}
		if _, err := os.Stat(real); err != nil {
			continue
		}
		state.seenFiles[real] = true
		thumb := real
		if kind != "image" {
			thumb = generateThumbnail(real, state.cache, state.ffmpeg)
		}
		nameValue := pythonStem(real)
		if nameValue == "" {
			nameValue = filepath.Base(real)
		}
		state.wallpapers = append(state.wallpapers, wallpaperEntry{
			Path:   real,
			Name:   nameValue,
			Kind:   kind,
			Thumb:  thumb,
			Folder: filepath.Dir(real),
		})
	}
	for _, entry := range dirs {
		if len(state.wallpapers) >= maxWallpapers {
			return
		}
		full := filepath.Join(folder, entry.Name())
		info, err := os.Stat(full)
		if err != nil || !info.IsDir() {
			continue
		}
		state.walk(root, full)
	}
}

func scanWallpapers(dirs []string, cache string) scanResponse {
	folders := collectScanDirs(dirs)
	ffmpeg := resolveTool("", "ffmpeg")
	state := &scanState{
		cache:     cache,
		ffmpeg:    ffmpeg,
		seenFiles: map[string]bool{},
	}
	for _, folder := range folders {
		if len(state.wallpapers) >= maxWallpapers {
			break
		}
		state.walk(folder, folder)
	}
	wallpapers := state.wallpapers
	if wallpapers == nil {
		wallpapers = []wallpaperEntry{}
	}
	sort.SliceStable(wallpapers, func(i, j int) bool {
		left := wallpapers[i]
		right := wallpapers[j]
		leftFold := caseFold(left.Name)
		rightFold := caseFold(right.Name)
		if leftFold != rightFold {
			return leftFold < rightFold
		}
		if left.Name != right.Name {
			return left.Name < right.Name
		}
		return left.Path < right.Path
	})
	return scanResponse{Wallpapers: wallpapers, Folders: folders}
}

func tryMatugen(binary, colorSource, scheme string) map[string]Palette {
	if binary == "" {
		return nil
	}
	command := []string{
		binary,
		"image",
		colorSource,
		"--dry-run",
		"-j", "hex",
		"-t", scheme,
		"-m", "dark",
		"--prefer", "saturation",
	}
	result := runCommand(command, matugenTimeout)
	if result == nil || result.returncode != 0 {
		return nil
	}
	parsed := parseMatugenOutput(string(result.stdout))
	if parsed == nil {
		return nil
	}
	palettes, err := buildPalettesFromMatugen(parsed)
	if err != nil {
		return nil
	}
	return palettes
}

func extractFrame(ffmpeg, source, frame string) error {
	command := []string{
		ffmpeg,
		"-y",
		"-i", source,
		"-frames:v", "1",
		"-vf", "scale=256:-1",
		frame,
	}
	result := runCommand(command, ffmpegTimeout)
	if result == nil {
		return NewError("No se pudo ejecutar ffmpeg para extraer un fotograma del wallpaper", 1)
	}
	if result.returncode != 0 || !isFile(frame) {
		return NewError("No se pudo extraer un fotograma del wallpaper con ffmpeg", 1)
	}
	return nil
}

func fallbackFromFFmpeg(ffmpeg, colorSource string) (map[string]Palette, error) {
	if ffmpeg == "" {
		return nil, NewError("No se pudo extraer la paleta: matugen no está disponible o falló y ffmpeg no está instalado", 1)
	}
	command := []string{
		ffmpeg,
		"-y",
		"-i", colorSource,
		"-frames:v", "1",
		"-vf", "scale=32:32",
		"-f", "rawvideo",
		"-pix_fmt", "rgb24",
		"-",
	}
	result := runCommand(command, ffmpegTimeout)
	if result == nil {
		return nil, NewError("No se pudo ejecutar ffmpeg para extraer los colores del wallpaper", 1)
	}
	if result.returncode != 0 {
		return nil, NewError("No se pudo extraer la paleta del wallpaper con ffmpeg", 1)
	}
	if len(result.stdout) < 3 {
		return nil, NewError("ffmpeg no devolvió píxeles RGB para calcular la paleta", 1)
	}
	palettes, err := buildFallbackPalettes(result.stdout)
	if err != nil {
		return nil, NewError(fmt.Sprintf("Píxeles RGB inválidos: %v", err), 1)
	}
	return palettes, nil
}

func writePaletteFiles(cache string, palettes map[string]Palette) ([]string, error) {
	if err := os.MkdirAll(cache, 0o755); err != nil {
		return nil, NewError(fmt.Sprintf("No se pudo preparar la caché: %v", err), 1)
	}
	files := []string{}
	for _, style := range styles {
		target := filepath.Join(cache, "colors-wallpaper-"+style+".json")
		if err := AtomicWriteJSON(target, palettes[style]); err != nil {
			return nil, NewError(fmt.Sprintf("No se pudo escribir la paleta %s: %v", filepath.Base(target), err), 1)
		}
		files = append(files, target)
	}
	return files, nil
}

func extractWallpaper(sourceArg, cache, scheme, matugenArg, ffmpegArg string) (extractResponse, error) {
	expanded := ExpandUser(sourceArg)
	source := expanded
	if abs, err := filepath.Abs(expanded); err == nil {
		source = abs
	}
	info, err := os.Stat(source)
	if err != nil {
		if os.IsNotExist(err) {
			return extractResponse{}, NewError(fmt.Sprintf("El archivo no existe: %s", source), 1)
		}
		return extractResponse{}, NewError(fmt.Sprintf("No se pudo leer el archivo: %v", err), 1)
	}
	if info.IsDir() || !info.Mode().IsRegular() {
		return extractResponse{}, NewError(fmt.Sprintf("La ruta no es un archivo: %s", source), 1)
	}
	suffix := strings.ToLower(pythonSuffix(source))
	kind, ok := extensionKinds[suffix]
	if !ok {
		label := suffix
		if label == "" {
			label = "(sin extensión)"
		}
		return extractResponse{}, NewError(fmt.Sprintf("Formato no soportado para extraer color: %s", label), 1)
	}
	if info.Size() > maxSourceBytes {
		return extractResponse{}, NewError(fmt.Sprintf("El archivo es demasiado grande (%d bytes)", info.Size()), 1)
	}
	if !schemePattern.MatchString(scheme) {
		return extractResponse{}, NewError(fmt.Sprintf("Esquema de matugen inválido: %s", scheme), 1)
	}
	if exists(cache) && !isDir(cache) {
		return extractResponse{}, NewError(fmt.Sprintf("La caché no es un directorio: %s", cache), 1)
	}
	ffmpeg := resolveTool(ffmpegArg, "ffmpeg")
	matugen := resolveTool(matugenArg, "matugen")

	framePath := ""
	defer func() {
		if framePath != "" {
			_ = os.Remove(framePath)
		}
	}()

	colorSource := source
	if kind == "animated" || kind == "video" {
		if ffmpeg == "" {
			return extractResponse{}, NewError(fmt.Sprintf("Se necesita ffmpeg para extraer un fotograma de %s", filepath.Base(source)), 1)
		}
		if err := os.MkdirAll(cache, 0o755); err != nil {
			return extractResponse{}, NewError(fmt.Sprintf("No se pudo crear la caché: %v", err), 1)
		}
		tmp, err := os.CreateTemp(cache, ".wallpaper-frame-*.png")
		if err != nil {
			return extractResponse{}, NewError(fmt.Sprintf("No se pudo crear la caché: %v", err), 1)
		}
		framePath = tmp.Name()
		_ = tmp.Close()
		_ = os.Remove(framePath)
		if err := extractFrame(ffmpeg, source, framePath); err != nil {
			return extractResponse{}, err
		}
		colorSource = framePath
	}

	palettes := tryMatugen(matugen, colorSource, scheme)
	if palettes == nil {
		palettes, err = fallbackFromFFmpeg(ffmpeg, colorSource)
		if err != nil {
			return extractResponse{}, err
		}
	}
	files, err := writePaletteFiles(cache, palettes)
	if err != nil {
		return extractResponse{}, err
	}
	return extractResponse{
		Ok:      true,
		Source:  source,
		Scheme:  scheme,
		Palette: palettes["material"],
		Files:   files,
	}, nil
}

func frameCacheValid(metaPath, framePath, source string, mtimeNs, size int64) bool {
	info, err := os.Stat(framePath)
	if err != nil || !info.Mode().IsRegular() || info.Size() <= 0 {
		return false
	}
	raw, err := os.ReadFile(metaPath)
	if err != nil {
		return false
	}
	var meta frameMeta
	if err := json.Unmarshal(raw, &meta); err != nil {
		return false
	}
	return meta.Source == source && meta.MtimeNs == mtimeNs && meta.Size == size
}

// Frame devuelve una imagen fija con el primer fotograma de un GIF o vídeo.
// cacheArg acepta la caché literal como --cache (se resuelve igual que en CLI).
func Frame(sourceArg string, cacheArg string, ffmpegArg string) (FrameResult, error) {
	raw := strings.TrimSpace(sourceArg)
	if raw == "" {
		return FrameResult{}, NewError("Falta la ruta del wallpaper.", 2)
	}
	expanded := ExpandUser(raw)
	source := expanded
	if abs, err := filepath.Abs(expanded); err == nil {
		source = abs
	}
	info, err := os.Stat(source)
	if err != nil {
		return FrameResult{}, NewError(fmt.Sprintf("No se puede leer el wallpaper %s: %v", source, err), 1)
	}
	if info.IsDir() || !info.Mode().IsRegular() {
		return FrameResult{}, NewError(fmt.Sprintf("No es un archivo válido: %s", source), 1)
	}
	kind, ok := extensionKinds[strings.ToLower(pythonSuffix(source))]
	if !ok {
		suffix := pythonSuffix(source)
		if suffix == "" {
			suffix = filepath.Base(source)
		}
		return FrameResult{}, NewError(fmt.Sprintf("Formato de wallpaper no reconocido: %s", suffix), 1)
	}
	if kind == "image" {
		return FrameResult{
			Ok:     true,
			Source: source,
			Path:   source,
			Kind:   "image",
			Cached: false,
		}, nil
	}

	cache := CacheDirFor(cacheArg)
	realSource := realPath(source)
	key := sha1Hex(realSource)
	framesDir := filepath.Join(cache, "wallpapers", "frames")
	ext := ".jpg"
	if kind == "animated" {
		ext = ".png"
	}
	target := filepath.Join(framesDir, key+ext)
	meta := filepath.Join(framesDir, key+".json")
	mtimeNs := info.ModTime().UnixNano()
	size := info.Size()
	if frameCacheValid(meta, target, realSource, mtimeNs, size) {
		return FrameResult{
			Ok:     true,
			Source: source,
			Path:   target,
			Kind:   "image",
			Cached: true,
		}, nil
	}

	ffmpeg := resolveTool(ffmpegArg, "ffmpeg")
	if ffmpeg == "" {
		return FrameResult{}, NewError(fmt.Sprintf("Se necesita ffmpeg para extraer el primer fotograma de %s.", filepath.Base(source)), 1)
	}
	if err := os.MkdirAll(framesDir, 0o755); err != nil {
		return FrameResult{}, NewError(fmt.Sprintf("No se pudo preparar la caché de fotogramas: %v", err), 1)
	}
	tmp, err := os.CreateTemp(framesDir, "."+key+"-*"+ext)
	if err != nil {
		return FrameResult{}, NewError(fmt.Sprintf("No se pudo preparar la caché de fotogramas: %v", err), 1)
	}
	tmpPath := tmp.Name()
	_ = tmp.Close()
	defer func() { _ = os.Remove(tmpPath) }()

	command := []string{ffmpeg, "-y", "-i", source, "-frames:v", "1"}
	if kind == "video" {
		command = append(command, "-q:v", "2")
	}
	command = append(command, tmpPath)
	result := runCommand(command, ffmpegTimeout)
	tmpInfo, statErr := os.Stat(tmpPath)
	if result == nil || result.returncode != 0 || statErr != nil || tmpInfo.Size() <= 0 {
		return FrameResult{}, NewError(fmt.Sprintf("No se pudo extraer el primer fotograma del wallpaper %s con ffmpeg.", filepath.Base(source)), 1)
	}
	if err := os.Rename(tmpPath, target); err != nil {
		return FrameResult{}, NewError(fmt.Sprintf("No se pudo guardar el fotograma del wallpaper: %v", err), 1)
	}
	_ = AtomicWriteJSON(meta, frameMeta{
		Source:  realSource,
		MtimeNs: mtimeNs,
		Size:    size,
		Frame:   filepath.Base(target),
	})
	return FrameResult{
		Ok:     true,
		Source: source,
		Path:   target,
		Kind:   "image",
		Cached: false,
	}, nil
}

// ---------------------------------------------------------------------------
// CLI
// ---------------------------------------------------------------------------

type cliArgs struct {
	command     string
	positionals []string
	dirs        []string
	cache       string
	scheme      string
	matugen     string
	ffmpeg      string
}

func parseCLI(argv []string) (cliArgs, error) {
	if len(argv) == 0 {
		return cliArgs{}, NewError("Se requiere un subcomando: scan, extract o frame.", 2)
	}
	result := cliArgs{command: argv[0], scheme: "scheme-tonal-spot"}
	rest := argv[1:]
	switch result.command {
	case "scan":
		for i := 0; i < len(rest); i++ {
			arg := rest[i]
			name, value, hasValue := cutOption(arg)
			switch name {
			case "--dir":
				if !hasValue {
					if i+1 >= len(rest) {
						return cliArgs{}, NewError("falta el valor de --dir", 2)
					}
					i++
					value = rest[i]
				}
				result.dirs = append(result.dirs, value)
			case "--cache":
				if !hasValue {
					if i+1 >= len(rest) {
						return cliArgs{}, NewError("falta el valor de --cache", 2)
					}
					i++
					value = rest[i]
				}
				result.cache = value
			default:
				return cliArgs{}, NewError(fmt.Sprintf("argumento no reconocido: %s", arg), 2)
			}
		}
	case "extract", "frame":
		for i := 0; i < len(rest); i++ {
			arg := rest[i]
			name, value, hasValue := cutOption(arg)
			if !strings.HasPrefix(arg, "-") {
				result.positionals = append(result.positionals, arg)
				continue
			}
			if name == "--cache" || name == "--scheme" || name == "--matugen" || name == "--ffmpeg" {
				if !hasValue {
					if i+1 >= len(rest) {
						return cliArgs{}, NewError(fmt.Sprintf("falta el valor de %s", name), 2)
					}
					i++
					value = rest[i]
				}
				switch name {
				case "--cache":
					result.cache = value
				case "--scheme":
					if result.command == "extract" {
						result.scheme = value
					} else {
						return cliArgs{}, NewError(fmt.Sprintf("argumento no reconocido: %s", arg), 2)
					}
				case "--matugen":
					if result.command == "extract" {
						result.matugen = value
					} else {
						return cliArgs{}, NewError(fmt.Sprintf("argumento no reconocido: %s", arg), 2)
					}
				case "--ffmpeg":
					result.ffmpeg = value
				}
				continue
			}
			return cliArgs{}, NewError(fmt.Sprintf("argumento no reconocido: %s", arg), 2)
		}
		if len(result.positionals) == 0 {
			return cliArgs{}, NewError("falta el argumento source", 2)
		}
		if len(result.positionals) > 1 {
			return cliArgs{}, NewError("demasiados argumentos posicionales", 2)
		}
	default:
		return cliArgs{}, NewError(fmt.Sprintf("Subcomando desconocido: %s", result.command), 2)
	}
	return result, nil
}

func cutOption(arg string) (string, string, bool) {
	if !strings.HasPrefix(arg, "--") {
		return arg, "", false
	}
	if index := strings.Index(arg, "="); index >= 0 {
		return arg[:index], arg[index+1:], true
	}
	return arg, "", false
}

// RunCLI ejecuta el CLI y devuelve el código de salida.
func RunCLI(argv []string) int {
	args, err := parseCLI(argv)
	if err != nil {
		EmitError(err.Error())
		return err.(*Error).Code
	}
	var payload any
	var runErr error
	switch args.command {
	case "scan":
		cache := CacheDirFor(args.cache)
		payload = scanWallpapers(args.dirs, cache)
	case "extract":
		cache := CacheDirFor(args.cache)
		var response extractResponse
		response, runErr = extractWallpaper(
			args.positionals[0],
			cache,
			args.scheme,
			args.matugen,
			args.ffmpeg,
		)
		payload = response
	case "frame":
		var response FrameResult
		response, runErr = Frame(args.positionals[0], args.cache, args.ffmpeg)
		payload = response
	}
	if runErr != nil {
		if controlled, ok := runErr.(*Error); ok {
			EmitError(controlled.Message)
			return controlled.Code
		}
		EmitError("Error inesperado: " + runErr.Error())
		return 1
	}
	EmitJSON(os.Stdout, payload)
	return 0
}
