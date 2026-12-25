package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"time"

	"caparazon/backend/internal/kdeutil"
)

func xdgUserDir(kind, fallback string) string {
	tool := kdeutil.Which("xdg-user-dir")
	if tool != "" {
		res := kdeutil.Run(tool, kind)
		if res.Code == 0 {
			if value := trimSpace(res.Stdout); value != "" {
				return value
			}
		}
	}
	return fallback
}

func trimSpace(value string) string {
	start := 0
	end := len(value)
	for start < end && (value[start] == ' ' || value[start] == '\n' || value[start] == '\t' || value[start] == '\r') {
		start++
	}
	for end > start && (value[end-1] == ' ' || value[end-1] == '\n' || value[end-1] == '\t' || value[end-1] == '\r') {
		end--
	}
	return value[start:end]
}

func screenshotPath() string {
	pictures := xdgUserDir("PICTURES", filepath.Join(kdeutil.Home(), "Pictures"))
	folder := filepath.Join(pictures, "Capturas")
	_ = os.MkdirAll(folder, 0o755)
	name := "Captura from " + time.Now().Format("2006-01-02 15-04-05") + ".png"
	return filepath.Join(folder, name)
}

var spectacleScreenshotFlags = map[string]string{
	"full":   "-f",
	"window": "-a",
	"region": "-r",
}

func screenshot(mode string) int {
	flag, ok := spectacleScreenshotFlags[mode]
	if !ok {
		fmt.Fprintf(os.Stderr, "screenshot: modo inválido: %s (full|window|region)\n", mode)
		return 2
	}
	path := screenshotPath()
	spectacle := kdeutil.Which("spectacle")
	if spectacle == "" {
		fmt.Fprintln(os.Stderr, "screenshot: spectacle no está instalado")
		return 1
	}
	res := kdeutil.Run(spectacle, "-b", "-n", flag, "-o", path)
	if res.Code != 0 {
		fmt.Fprintln(os.Stderr, "screenshot: falló el capturador de kwin")
		return 1
	}
	kdeutil.PrintJSON(map[string]any{
		"path":       path,
		"compositor": "kwin",
		"mode":       mode,
	})
	return 0
}

func openPath(path string) int {
	target := kdeutil.Abs(path)
	if _, err := os.Stat(target); err != nil {
		fmt.Fprintf(os.Stderr, "open: no existe: %s\n", path)
		return 1
	}
	opener := kdeutil.Which("xdg-open")
	if opener == "" {
		fmt.Fprintln(os.Stderr, "open: xdg-open no está instalado")
		return 1
	}
	cmd := exec.Command(opener, target)
	cmd.Stdout = nil
	cmd.Stderr = nil
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true}
	if err := cmd.Start(); err != nil {
		fmt.Fprintf(os.Stderr, "open: no se pudo abrir: %v\n", err)
		return 1
	}
	time.Sleep(100 * time.Millisecond)
	_ = cmd.Process.Release()
	return 0
}
