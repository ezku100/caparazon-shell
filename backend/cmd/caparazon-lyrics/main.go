// Letras desde LRCLIB con mejora opcional a tiempos por palabra vía lrcmux.
//
// Uso: caparazon-lyrics <artista> <título> <álbum> <duración>
//
// Imprime una línea JSON por resultado:
//  1. lo de LRCLIB, en cuanto llega (la letra aparece rápido);
//  2. si lrcmux trae marcas <mm:ss.xx> por palabra, esa línea la reemplaza.
//
// Lo mejor se guarda en $XDG_CACHE_HOME/caparazon/lyrics/<sha1>.json (o
// ~/.cache/caparazon/lyrics/<sha1>.json si XDG_CACHE_HOME no está definido)
// para no volver a pedirlo.
package main

import (
	"crypto/sha1"
	"encoding/hex"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

const userAgent = "Caparazón (quickshell)"

var wordMarker = regexp.MustCompile(`(?:<|\\u003[cC])[0-9]+:[0-9]+`)

func cacheDir() string {
	if xdg := strings.TrimSpace(os.Getenv("XDG_CACHE_HOME")); xdg != "" {
		return filepath.Join(xdg, "caparazon", "lyrics")
	}
	home := os.Getenv("HOME")
	if home == "" {
		if resolved, err := os.UserHomeDir(); err == nil {
			home = resolved
		} else {
			home = "."
		}
	}
	return filepath.Join(home, ".cache", "caparazon", "lyrics")
}

func writeCacheFile(path string, data []byte) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(dir, "."+filepath.Base(path)+".*.tmp")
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
	if _, err := tmp.Write(data); err != nil {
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
	if err := os.Chmod(tmpName, 0o644); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func cacheKey(artist, title string) string {
	sum := sha1.Sum([]byte(artist + "|" + title))
	return hex.EncodeToString(sum[:])
}

func get(endpoint string, params url.Values) (string, bool) {
	client := &http.Client{Timeout: 8 * time.Second}
	requestURL := endpoint
	if encoded := params.Encode(); encoded != "" {
		requestURL += "?" + encoded
	}
	request, err := http.NewRequest(http.MethodGet, requestURL, nil)
	if err != nil {
		return "", false
	}
	request.Header.Set("User-Agent", userAgent)
	response, err := client.Do(request)
	if err != nil {
		return "", false
	}
	defer response.Body.Close()
	if response.StatusCode < 200 || response.StatusCode >= 300 {
		_, _ = io.Copy(io.Discard, response.Body)
		return "", false
	}
	body, err := io.ReadAll(response.Body)
	if err != nil {
		return "", false
	}
	cleaned := strings.NewReplacer("\n", "", "\r", "").Replace(string(body))
	return cleaned, true
}

func lrclibParams(artist, title, album, duration string) url.Values {
	params := url.Values{}
	params.Set("artist_name", artist)
	params.Set("track_name", title)
	params.Set("album_name", album)
	params.Set("duration", duration)
	return params
}

func lrclibNoDuration(artist, title, album string) url.Values {
	params := url.Values{}
	params.Set("artist_name", artist)
	params.Set("track_name", title)
	params.Set("album_name", album)
	return params
}

func lrcmuxParams(artist, title, album, duration string) url.Values {
	params := lrclibParams(artist, title, album, duration)
	params.Set("level", "word")
	return params
}

func main() {
	if len(os.Args) < 3 {
		return
	}
	artist := os.Args[1]
	title := os.Args[2]
	album := ""
	duration := "0"
	if len(os.Args) > 3 {
		album = os.Args[3]
	}
	if len(os.Args) > 4 {
		duration = os.Args[4]
	}

	dir := cacheDir()
	_ = os.MkdirAll(dir, 0o755)
	cachePath := filepath.Join(dir, cacheKey(artist, title)+".json") // atómico al guardar
	if info, err := os.Stat(cachePath); err == nil && info.Size() > 0 {
		if data, err := os.ReadFile(cachePath); err == nil {
			os.Stdout.Write(data)
			os.Stdout.WriteString("\n")
			return
		}
	}

	base := ""
	if body, ok := get("https://lrclib.net/api/get", lrclibParams(artist, title, album, duration)); ok {
		base = body
	} else if body, ok := get("https://lrclib.net/api/get", lrclibNoDuration(artist, title, album)); ok {
		base = body
	} else {
		params := url.Values{}
		params.Set("q", artist+" "+title)
		if body, ok := get("https://lrclib.net/api/search", params); ok {
			base = body
		}
	}
	if base == "[]" {
		base = ""
	}
	best := base
	if base != "" {
		os.Stdout.WriteString(base + "\n")
	}

	word := ""
	if body, ok := get("https://lrcmux.dev/api/get", lrcmuxParams(artist, title, album, duration)); ok {
		word = body
	}
	if word != "" && wordMarker.MatchString(word) {
		best = word
		os.Stdout.WriteString(word + "\n")
	} else if base == "" && word != "" && word != "[]" {
		best = word
		os.Stdout.WriteString(word + "\n")
	}
	if best == "" {
		os.Exit(1)
	}
	_ = writeCacheFile(cachePath, []byte(best))
}
