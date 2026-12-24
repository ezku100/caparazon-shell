package main

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

var nightlightLevels = map[string]int{
	"soft":   4000,
	"medium": 3500,
	"strong": 3000,
}

const kdeNightlightGroup = "NightColor"

func nightlightStatePath() string {
	return filepath.Join(kdeutil.CacheHome(), "caparazon", "nightlight.json")
}

func readNightlightStateFile() map[string]any {
	data, err := kdeutil.ReadJSONMap(nightlightStatePath())
	if err != nil {
		return nil
	}
	return data
}

func writeNightlightStateFile(state map[string]any) {
	if err := kdeutil.WriteJSON(nightlightStatePath(), state); err != nil {
		fmt.Fprintf(os.Stderr, "nightlight: no se pudo guardar el estado: %v\n", err)
	}
}

func clearNightlightStateFile() {
	_ = os.Remove(nightlightStatePath())
}

func nightlightLevelForTemperature(temperature int) string {
	for level, value := range nightlightLevels {
		if value == temperature {
			return level
		}
	}
	return ""
}

func kwinVersion() (int, int, bool) {
	for _, name := range []string{"kwin_wayland", "kwin_x11"} {
		tool := kdeutil.Which(name)
		if tool == "" {
			continue
		}
		res := kdeutil.Run(tool, "--version")
		match := regexp.MustCompile(`(\d+)\.(\d+)`).FindStringSubmatch(res.Stdout)
		if match != nil {
			major, _ := strconv.Atoi(match[1])
			minor, _ := strconv.Atoi(match[2])
			return major, minor, true
		}
	}
	return 0, 0, false
}

func kwinConstantMode() string {
	major, minor, ok := kwinVersion()
	if ok && (major < 6 || (major == 6 && minor < 5)) {
		return "3"
	}
	return "0"
}

func nightlightState() map[string]any {
	writer := kdeutil.Which("kwriteconfig6")
	active := strings.ToLower(strings.TrimSpace(kdeutil.KConfigRead("kwinrc", kdeNightlightGroup, "Active")))
	enabled := active == "true" || active == "1"
	rawTemperature := kdeutil.KConfigRead("kwinrc", kdeNightlightGroup, "NightTemperature")
	temperature, err := strconv.Atoi(strings.TrimSpace(rawTemperature))
	if err != nil {
		temperature = 0
	}
	level := "off"
	var backend any = nil
	if enabled {
		level = nightlightLevelForTemperature(temperature)
		if level == "" {
			level = "off"
		}
		backend = "kwin"
	}
	var errValue any = nil
	if writer == "" {
		errValue = "kwriteconfig6 no está instalado"
	}
	return map[string]any{
		"available":   writer != "",
		"enabled":     enabled,
		"level":       level,
		"temperature": temperature,
		"backend":     backend,
		"error":       errValue,
	}
}

func nightlightApply(level string) int {
	temperature, ok := nightlightLevels[level]
	if !ok {
		fmt.Fprintln(os.Stderr, "nightlight: nivel desconocido (soft, medium o strong)")
		return 2
	}
	if kdeutil.Which("kwriteconfig6") == "" {
		fmt.Fprintln(os.Stderr, "nightlight: kwriteconfig6 no está instalado")
		return 1
	}
	state := readNightlightStateFile()
	var previous any
	if state != nil {
		if backend, _ := state["backend"].(string); backend == "kwin" {
			if prev, ok := state["previous"].(map[string]any); ok {
				previous = prev
			}
		}
	}
	if previous == nil {
		readOrNil := func(key string) any {
			value := kdeutil.KConfigRead("kwinrc", kdeNightlightGroup, key)
			if value == "" {
				return nil
			}
			return value
		}
		previous = map[string]any{
			"Active":           readOrNil("Active"),
			"Mode":             readOrNil("Mode"),
			"NightTemperature": readOrNil("NightTemperature"),
		}
	}
	written := kdeutil.KConfigWrite("kwinrc", kdeNightlightGroup, "Mode", kwinConstantMode(), false) &&
		kdeutil.KConfigWrite("kwinrc", kdeNightlightGroup, "NightTemperature", strconv.Itoa(temperature), true) &&
		kdeutil.KConfigWrite("kwinrc", kdeNightlightGroup, "Active", "true", true)
	if !written {
		fmt.Fprintln(os.Stderr, "nightlight: KWin rechazó la configuración")
		return 1
	}
	writeNightlightStateFile(map[string]any{
		"backend":     "kwin",
		"level":       level,
		"temperature": temperature,
		"previous":    previous,
	})
	return 0
}

func nightlightOff() int {
	if kdeutil.Which("kwriteconfig6") == "" {
		fmt.Fprintln(os.Stderr, "nightlight: kwriteconfig6 no está instalado")
		return 1
	}
	state := readNightlightStateFile()
	if state != nil {
		if backend, _ := state["backend"].(string); backend == "kwin" {
			if previous, ok := state["previous"].(map[string]any); ok {
				if modeVal, ok := previous["Mode"]; ok && modeVal != nil {
					mode := fmt.Sprint(modeVal)
					if kwinConstantMode() == "0" && mode != "0" && mode != "1" {
						mode = "1"
					}
					kdeutil.KConfigWrite("kwinrc", kdeNightlightGroup, "Mode", mode, false)
				}
				if tempVal, ok := previous["NightTemperature"]; ok && tempVal != nil {
					kdeutil.KConfigWrite("kwinrc", kdeNightlightGroup, "NightTemperature", fmt.Sprint(tempVal), false)
				}
			}
		}
	}
	kdeutil.KConfigWrite("kwinrc", kdeNightlightGroup, "Active", "false", true)
	clearNightlightStateFile()
	return 0
}
