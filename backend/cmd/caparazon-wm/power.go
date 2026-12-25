package main

import (
	"fmt"
	"os"
	"regexp"
	"strings"

	"caparazon/backend/internal/kdeutil"
)

type powerProfileProvider interface {
	backend() string
	available() bool
	read() (string, []string)
	apply(profile string) bool
}

type ppdPowerProfile struct{}

func (ppdPowerProfile) backend() string { return "ppd" }
func (ppdPowerProfile) available() bool { return kdeutil.Which("powerprofilesctl") != "" }

var ppdProfileLine = regexp.MustCompile(`^\s*(?:\*\s*)?([A-Za-z0-9_-]+):\s*$`)

func (ppdPowerProfile) read() (string, []string) {
	tool := kdeutil.Which("powerprofilesctl")
	if tool == "" {
		return "", nil
	}
	listing := kdeutil.Run(tool, "list")
	choices := []string{}
	for _, line := range strings.Split(listing.Stdout, "\n") {
		if match := ppdProfileLine.FindStringSubmatch(strings.TrimSuffix(line, "\r")); match != nil {
			choices = append(choices, match[1])
		}
	}
	active := kdeutil.Run(tool, "get")
	profile := ""
	if active.Code == 0 {
		profile = strings.TrimSpace(active.Stdout)
	}
	return profile, choices
}

func (ppdPowerProfile) apply(profile string) bool {
	tool := kdeutil.Which("powerprofilesctl")
	if tool == "" {
		return false
	}
	return kdeutil.Run(tool, "set", profile).Code == 0
}

type solidPowerProfile struct{}

func (solidPowerProfile) backend() string { return "solid" }
func (solidPowerProfile) available() bool { return kdeutil.Which("qdbus6") != "" }

func (s solidPowerProfile) call(method string, args ...string) kdeutil.Result {
	tool := kdeutil.Which("qdbus6")
	if tool == "" {
		return kdeutil.Result{Code: 127}
	}
	all := append([]string{
		"org.kde.Solid.PowerManagement",
		"/org/kde/Solid/PowerManagement/Actions/PowerProfile",
		"org.kde.Solid.PowerManagement.Actions.PowerProfile." + method,
	}, args...)
	return kdeutil.Run(tool, all...)
}

func (s solidPowerProfile) read() (string, []string) {
	choices := []string{}
	listed := s.call("profileChoices")
	if listed.Code == 0 {
		for _, line := range strings.Split(listed.Stdout, "\n") {
			if value := strings.TrimSpace(line); value != "" {
				choices = append(choices, value)
			}
		}
	}
	profile := ""
	current := s.call("currentProfile")
	if current.Code == 0 {
		profile = strings.TrimSpace(current.Stdout)
	}
	return profile, choices
}

func (s solidPowerProfile) apply(profile string) bool {
	return s.call("setProfile", profile).Code == 0
}

type steamosPowerProfile struct{}

func (steamosPowerProfile) backend() string { return "steamos" }
func (steamosPowerProfile) available() bool { return kdeutil.Which("steamosctl") != "" }

var steamosProfileLine = regexp.MustCompile(`^\s*[-*]\s*([A-Za-z0-9_-]+)\s*$`)

func (steamosPowerProfile) read() (string, []string) {
	tool := kdeutil.Which("steamosctl")
	if tool == "" {
		return "", nil
	}
	listing := kdeutil.Run(tool, "get-available-performance-profiles")
	choices := []string{}
	for _, line := range strings.Split(listing.Stdout, "\n") {
		if match := steamosProfileLine.FindStringSubmatch(strings.TrimSuffix(line, "\r")); match != nil {
			choices = append(choices, match[1])
		}
	}
	profile := ""
	current := kdeutil.Run(tool, "get-performance-profile")
	if current.Code == 0 {
		raw := strings.TrimSpace(current.Stdout)
		if raw != "" {
			lines := strings.Split(raw, "\n")
			last := lines[len(lines)-1]
			if index := strings.LastIndex(last, ":"); index >= 0 {
				profile = strings.TrimSpace(last[index+1:])
			} else {
				profile = strings.TrimSpace(last)
			}
		}
	}
	return profile, choices
}

func (steamosPowerProfile) apply(profile string) bool {
	tool := kdeutil.Which("steamosctl")
	if tool == "" {
		return false
	}
	return kdeutil.Run(tool, "set-performance-profile", profile).Code == 0
}

func powerProfileProviderFor() powerProfileProvider {
	providers := []powerProfileProvider{
		solidPowerProfile{},
		ppdPowerProfile{},
		steamosPowerProfile{},
	}
	for _, provider := range providers {
		if !provider.available() {
			continue
		}
		_, choices := provider.read()
		if len(choices) > 0 {
			return provider
		}
	}
	return nil
}

func powerProfileState() map[string]any {
	provider := powerProfileProviderFor()
	if provider == nil {
		return map[string]any{
			"profile": nil,
			"choices": []string{},
			"backend": "none",
		}
	}
	profile, choices := provider.read()
	var profileValue any = profile
	if profile == "" {
		profileValue = nil
	}
	if choices == nil {
		choices = []string{}
	}
	return map[string]any{
		"profile": profileValue,
		"choices": choices,
		"backend": provider.backend(),
	}
}

func powerProfileApply(profile string) int {
	provider := powerProfileProviderFor()
	if provider == nil {
		fmt.Fprintln(os.Stderr, "power-profile: no hay backend de perfil energético disponible")
		return 1
	}
	_, choices := provider.read()
	if len(choices) == 0 {
		fmt.Fprintln(os.Stderr, "power-profile: no se pudo leer la lista de perfiles")
		return 1
	}
	found := false
	for _, choice := range choices {
		if choice == profile {
			found = true
			break
		}
	}
	if !found {
		fmt.Fprintf(os.Stderr, "power-profile: perfil desconocido: %s (disponibles: %s)\n",
			profile, strings.Join(choices, ", "))
		return 1
	}
	if !provider.apply(profile) {
		fmt.Fprintf(os.Stderr, "power-profile: no se pudo aplicar el perfil: %s\n", profile)
		return 1
	}
	return 0
}
