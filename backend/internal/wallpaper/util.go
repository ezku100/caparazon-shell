// Paquete wallpaper implementa el backend de fondos y paletas de Caparazón Shell.
package wallpaper

import (
	"bytes"
	"context"
	"crypto/sha1"
	"encoding/hex"
	"encoding/json"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

// Error es un error controlado del CLI con mensaje y código de salida.
type Error struct {
	Message string
	Code    int
}

func (e *Error) Error() string { return e.Message }

// NewError crea un error controlado; un código 0 se trata como 1.
func NewError(message string, code int) *Error {
	if code == 0 {
		code = 1
	}
	return &Error{Message: message, Code: code}
}

// MarshalCompact serializa JSON compacto sin escapar HTML, con UTF-8 literal.
func MarshalCompact(payload any) ([]byte, error) {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if err := encoder.Encode(payload); err != nil {
		return nil, err
	}
	out := buffer.Bytes()
	if len(out) > 0 && out[len(out)-1] == '\n' {
		out = out[:len(out)-1]
	}
	return out, nil
}

// EmitJSON escribe una línea JSON compacta en el escritor indicado.
func EmitJSON(writer *os.File, payload any) {
	data, err := MarshalCompact(payload)
	if err != nil {
		data = []byte(`{"error":"no se pudo serializar la respuesta"}`)
	}
	_, _ = writer.Write(append(data, '\n'))
}

// EmitError escribe el error como JSON compacto por stderr.
func EmitError(message string) {
	EmitJSON(os.Stderr, map[string]string{"error": message})
}

// ExpandUser expande "~" y "~/..." usando el HOME del proceso.
func ExpandUser(path string) string {
	if path == "~" || strings.HasPrefix(path, "~/") {
		home, err := os.UserHomeDir()
		if err == nil && home != "" {
			if path == "~" {
				return home
			}
			return home + path[1:]
		}
	}
	return path
}

// CacheDirFor resuelve la caché de Caparazón: --cache literal o XDG.
func CacheDirFor(explicit string) string {
	if explicit != "" {
		expanded := ExpandUser(explicit)
		if abs, err := filepath.Abs(expanded); err == nil {
			return abs
		}
		return filepath.Clean(expanded)
	}
	xdg := strings.TrimSpace(os.Getenv("XDG_CACHE_HOME"))
	var base string
	if xdg != "" {
		base = ExpandUser(xdg)
	} else {
		home, err := os.UserHomeDir()
		if err != nil || home == "" {
			home = "."
		}
		base = filepath.Join(home, ".cache")
	}
	joined := filepath.Join(base, "caparazon")
	if abs, err := filepath.Abs(joined); err == nil {
		return abs
	}
	return filepath.Clean(joined)
}

// AtomicWriteJSON escribe JSON compacto con temporal en el mismo directorio.
func AtomicWriteJSON(path string, payload any) error {
	target := path
	parent := filepath.Dir(target)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	data, err := MarshalCompact(payload)
	if err != nil {
		return err
	}
	data = append(data, '\n')
	tmp, err := os.CreateTemp(parent, "."+filepath.Base(target)+"-*.tmp")
	if err != nil {
		return err
	}
	tmpName := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = tmp.Close()
			_ = os.Remove(tmpName)
		}
	}()
	if _, err := tmp.Write(data); err != nil {
		return err
	}
	if err := tmp.Sync(); err != nil {
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	_ = os.Chmod(tmpName, 0o644)
	if err := os.Rename(tmpName, target); err != nil {
		return err
	}
	cleanup = false
	return nil
}

type cmdResult struct {
	stdout     []byte
	stderr     []byte
	returncode int
}

// runCommand ejecuta un subproceso con timeout; devuelve nil si no arranca o
// si expira.
func runCommand(command []string, timeout time.Duration) *cmdResult {
	if len(command) == 0 {
		return nil
	}
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, command[0], command[1:]...)
	var stdout, stderr bytes.Buffer
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr
	err := cmd.Run()
	if ctx.Err() != nil {
		return nil
	}
	if err != nil {
		var exitErr *exec.ExitError
		if !errors.As(err, &exitErr) {
			return nil
		}
		return &cmdResult{
			stdout:     stdout.Bytes(),
			stderr:     stderr.Bytes(),
			returncode: exitErr.ExitCode(),
		}
	}
	return &cmdResult{
		stdout:     stdout.Bytes(),
		stderr:     stderr.Bytes(),
		returncode: 0,
	}
}

func isFile(path string) bool {
	info, err := os.Stat(path)
	if err != nil {
		return false
	}
	return info.Mode().IsRegular()
}

func isDir(path string) bool {
	info, err := os.Stat(path)
	if err != nil {
		return false
	}
	return info.IsDir()
}

// resolveTool usa la ruta explícita o busca el binario en PATH.
func resolveTool(explicit string, name string) string {
	if explicit != "" {
		return ExpandUser(explicit)
	}
	path, err := exec.LookPath(name)
	if err != nil {
		return ""
	}
	return path
}

func exists(path string) bool {
	_, err := os.Lstat(path)
	return err == nil
}

// pythonSuffix imita Path(name).suffix para extensiones sencillas.
func pythonSuffix(name string) string {
	base := filepath.Base(name)
	index := strings.LastIndex(base, ".")
	if index <= 0 || index == len(base)-1 {
		return ""
	}
	return base[index:]
}

// pythonStem imita Path(name).stem.
func pythonStem(name string) string {
	base := filepath.Base(name)
	suffix := pythonSuffix(base)
	if suffix == "" {
		return base
	}
	return strings.TrimSuffix(base, suffix)
}

func realPath(path string) string {
	if resolved, err := filepath.EvalSymlinks(path); err == nil {
		if abs, err := filepath.Abs(resolved); err == nil {
			return abs
		}
		return resolved
	}
	if abs, err := filepath.Abs(path); err == nil {
		return abs
	}
	return path
}

func sha1Hex(value string) string {
	sum := sha1.Sum([]byte(value))
	return hex.EncodeToString(sum[:])
}

func caseFold(value string) string {
	replacer := strings.NewReplacer("ß", "ss", "ẞ", "ss", "ς", "σ")
	return strings.ToLower(replacer.Replace(value))
}
