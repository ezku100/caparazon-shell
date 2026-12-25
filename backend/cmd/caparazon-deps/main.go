package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"os"
	"strings"
)

var families = []string{
	"debian", "arch", "fedora", "opensuse", "gentoo", "void", "alpine",
	"steamos", "bazzite", "nixos", "unknown",
}

func stringPtr(value string) *string {
	return &value
}

var packageMap = map[string]map[string]*string{
	"quickshell": {
		"debian": stringPtr("quickshell"), "arch": stringPtr("quickshell"),
		"fedora": stringPtr("quickshell"), "opensuse": stringPtr("quickshell"),
		"gentoo": stringPtr("gui-apps/quickshell"), "void": stringPtr("quickshell"),
		"alpine": stringPtr("quickshell"), "steamos": nil, "bazzite": nil, "nixos": nil,
	},
	"qml6-module-qtquick-effects": {
		"debian": stringPtr("qml6-module-qtquick-effects"), "arch": stringPtr("qt6-declarative"),
		"fedora": stringPtr("qt6-declarative"), "opensuse": stringPtr("qt6-declarative"),
		"gentoo": stringPtr("dev-qt/qtdeclarative"), "void": stringPtr("qt6-declarative"),
		"alpine": stringPtr("qt6-qtdeclarative"), "steamos": nil, "bazzite": nil, "nixos": nil,
	},
	"qml6-module-qtquick-layouts": {
		"debian": stringPtr("qml6-module-qtquick-layouts"), "arch": stringPtr("qt6-declarative"),
		"fedora": stringPtr("qt6-declarative"), "opensuse": stringPtr("qt6-declarative"),
		"gentoo": stringPtr("dev-qt/qtdeclarative"), "void": stringPtr("qt6-declarative"),
		"alpine": stringPtr("qt6-qtdeclarative"), "steamos": nil, "bazzite": nil, "nixos": nil,
	},
	"qml6-module-qtquick-shapes": {
		"debian": stringPtr("qml6-module-qtquick-shapes"), "arch": stringPtr("qt6-declarative"),
		"fedora": stringPtr("qt6-declarative"), "opensuse": stringPtr("qt6-declarative"),
		"gentoo": stringPtr("dev-qt/qtdeclarative"), "void": stringPtr("qt6-declarative"),
		"alpine": stringPtr("qt6-qtdeclarative"), "steamos": nil, "bazzite": nil, "nixos": nil,
	},
	"qml6-module-qtmultimedia": {
		"debian": stringPtr("qml6-module-qtmultimedia"), "arch": stringPtr("qt6-multimedia"),
		"fedora": stringPtr("qt6-qtmultimedia"), "opensuse": stringPtr("qt6-multimedia"),
		"gentoo": stringPtr("dev-qt/qtmultimedia"), "void": stringPtr("qt6-multimedia"),
		"alpine": stringPtr("qt6-qtmultimedia"), "steamos": nil, "bazzite": nil, "nixos": nil,
	},
	"matugen": {
		"debian": stringPtr("matugen"), "arch": stringPtr("matugen"),
		"fedora": stringPtr("matugen"), "opensuse": stringPtr("matugen"),
		"gentoo": stringPtr("gui-apps/matugen"), "void": stringPtr("matugen"),
		"alpine": stringPtr("matugen"), "steamos": nil, "bazzite": nil, "nixos": nil,
	},
	"python3": {
		"debian": stringPtr("python3"), "arch": stringPtr("python"),
		"fedora": stringPtr("python3"), "opensuse": stringPtr("python3"),
		"gentoo": stringPtr("dev-lang/python"), "void": stringPtr("python3"),
		"alpine": stringPtr("python3"), "steamos": stringPtr("python"),
		"bazzite": stringPtr("python3"), "nixos": nil,
	},
	"go": {
		"debian": stringPtr("golang-go"), "arch": stringPtr("go"),
		"fedora": stringPtr("golang"), "opensuse": stringPtr("go"),
		"gentoo": stringPtr("dev-lang/go"), "void": stringPtr("go"),
		"alpine": stringPtr("go"), "steamos": nil,
		"bazzite": nil, "nixos": nil,
	},
	"inotifywait": {
		"debian": stringPtr("inotify-tools"), "arch": stringPtr("inotify-tools"),
		"fedora": stringPtr("inotify-tools"), "opensuse": stringPtr("inotify-tools"),
		"gentoo": stringPtr("dev-util/inotify-tools"), "void": stringPtr("inotify-tools"),
		"alpine": stringPtr("inotify-tools"), "steamos": stringPtr("inotify-tools"),
		"bazzite": stringPtr("inotify-tools"), "nixos": nil,
	},
	"flock": {
		"debian": stringPtr("util-linux"), "arch": stringPtr("util-linux"),
		"fedora": stringPtr("util-linux"), "opensuse": stringPtr("util-linux"),
		"gentoo": stringPtr("sys-apps/util-linux"), "void": stringPtr("util-linux"),
		"alpine": stringPtr("util-linux"), "steamos": stringPtr("util-linux"),
		"bazzite": stringPtr("util-linux"), "nixos": nil,
	},
	"git": {
		"debian": stringPtr("git"), "arch": stringPtr("git"),
		"fedora": stringPtr("git"), "opensuse": stringPtr("git"),
		"gentoo": stringPtr("dev-vcs/git"), "void": stringPtr("git"),
		"alpine": stringPtr("git"), "steamos": stringPtr("git"),
		"bazzite": stringPtr("git"), "nixos": nil,
	},
	"kreadconfig6": {
		"debian": stringPtr("libkf6config-bin"), "arch": stringPtr("kconfig"),
		"fedora": stringPtr("kf6-kconfig"), "opensuse": stringPtr("kf6-kconfig"),
		"gentoo": stringPtr("kde-frameworks/kconfig"), "void": stringPtr("kconfig"),
		"alpine": stringPtr("kf6-kconfig"), "steamos": nil,
		"bazzite": stringPtr("kf6-kconfig"), "nixos": nil,
	},
	"kbuildsycoca6": {
		"debian": stringPtr("libkf6service-bin"), "arch": stringPtr("kservice"),
		"fedora": stringPtr("kf6-kservice"), "opensuse": stringPtr("kf6-kservice"),
		"gentoo": stringPtr("kde-frameworks/kservice"), "void": stringPtr("kservice"),
		"alpine": stringPtr("kf6-kservice"), "steamos": nil,
		"bazzite": stringPtr("kf6-kservice"), "nixos": nil,
	},
	"curl": {
		"debian": stringPtr("curl"), "arch": stringPtr("curl"),
		"fedora": stringPtr("curl"), "opensuse": stringPtr("curl"),
		"gentoo": stringPtr("net-misc/curl"), "void": stringPtr("curl"),
		"alpine": stringPtr("curl"), "steamos": stringPtr("curl"),
		"bazzite": stringPtr("curl"), "nixos": nil,
	},
	"wl-paste": {
		"debian": stringPtr("wl-clipboard"), "arch": stringPtr("wl-clipboard"),
		"fedora": stringPtr("wl-clipboard"), "opensuse": stringPtr("wl-clipboard"),
		"gentoo": stringPtr("gui-apps/wl-clipboard"), "void": stringPtr("wl-clipboard"),
		"alpine": stringPtr("wl-clipboard"), "steamos": stringPtr("wl-clipboard"),
		"bazzite": stringPtr("wl-clipboard"), "nixos": nil,
	},
	"mpv": {
		"debian": stringPtr("mpv"), "arch": stringPtr("mpv"),
		"fedora": stringPtr("mpv"), "opensuse": stringPtr("mpv"),
		"gentoo": stringPtr("media-video/mpv"), "void": stringPtr("mpv"),
		"alpine": stringPtr("mpv"), "steamos": stringPtr("mpv"),
		"bazzite": stringPtr("mpv"), "nixos": nil,
	},
	"cava": {
		"debian": stringPtr("cava"), "arch": stringPtr("cava"),
		"fedora": stringPtr("cava"), "opensuse": stringPtr("cava"),
		"gentoo": stringPtr("media-sound/cava"), "void": stringPtr("cava"),
		"alpine": stringPtr("cava"), "steamos": stringPtr("cava"),
		"bazzite": stringPtr("cava"), "nixos": nil,
	},
	"ddcutil": {
		"debian": stringPtr("ddcutil"), "arch": stringPtr("ddcutil"),
		"fedora": stringPtr("ddcutil"), "opensuse": stringPtr("ddcutil"),
		"gentoo": stringPtr("sys-apps/ddcutil"), "void": stringPtr("ddcutil"),
		"alpine": stringPtr("ddcutil"), "steamos": stringPtr("ddcutil"),
		"bazzite": stringPtr("ddcutil"), "nixos": nil,
	},
	"qdbus6": {
		"debian": stringPtr("qdbus-qt6"), "arch": stringPtr("qt6-tools"),
		"fedora": stringPtr("qt6-qttools"), "opensuse": stringPtr("qt6-tools"),
		"gentoo": stringPtr("dev-qt/qttools"), "void": stringPtr("qt6-tools"),
		"alpine": stringPtr("qt6-qttools"), "steamos": nil,
		"bazzite": stringPtr("qt6-qttools"), "nixos": nil,
	},
	"gdbus": {
		"debian": stringPtr("libglib2.0-bin"), "arch": stringPtr("glib2"),
		"fedora": stringPtr("glib2"), "opensuse": stringPtr("glib2"),
		"gentoo": stringPtr("dev-libs/glib"), "void": stringPtr("glib"),
		"alpine": stringPtr("glib"), "steamos": stringPtr("glib2"),
		"bazzite": stringPtr("glib2"), "nixos": nil,
	},
	"dbus-monitor": {
		"debian": stringPtr("dbus-bin"), "arch": stringPtr("dbus"),
		"fedora": stringPtr("dbus-tools"), "opensuse": stringPtr("dbus-1"),
		"gentoo": stringPtr("sys-apps/dbus"), "void": stringPtr("dbus"),
		"alpine": stringPtr("dbus"), "steamos": stringPtr("dbus"),
		"bazzite": stringPtr("dbus-tools"), "nixos": nil,
	},
	"kscreen-doctor": {
		"debian": stringPtr("libkscreen-bin"), "arch": stringPtr("libkscreen"),
		"fedora": stringPtr("libkscreen"), "opensuse": stringPtr("libkscreen"),
		"gentoo": stringPtr("kde-plasma/libkscreen"), "void": stringPtr("libkscreen"),
		"alpine": stringPtr("libkscreen"), "steamos": nil,
		"bazzite": stringPtr("libkscreen"), "nixos": nil,
	},
	"xdg-user-dir": {
		"debian": stringPtr("xdg-user-dirs"), "arch": stringPtr("xdg-user-dirs"),
		"fedora": stringPtr("xdg-user-dirs"), "opensuse": stringPtr("xdg-user-dirs"),
		"gentoo": stringPtr("x11-misc/xdg-user-dirs"), "void": stringPtr("xdg-user-dirs"),
		"alpine": stringPtr("xdg-user-dirs"), "steamos": stringPtr("xdg-user-dirs"),
		"bazzite": stringPtr("xdg-user-dirs"), "nixos": nil,
	},
	"flatpak": {
		"debian": stringPtr("flatpak"), "arch": stringPtr("flatpak"),
		"fedora": stringPtr("flatpak"), "opensuse": stringPtr("flatpak"),
		"gentoo": stringPtr("sys-apps/flatpak"), "void": stringPtr("flatpak"),
		"alpine": stringPtr("flatpak"), "steamos": stringPtr("flatpak"),
		"bazzite": stringPtr("flatpak"), "nixos": nil,
	},
}

var commandOrder = []string{
	"quickshell", "qml6-module-qtquick-effects", "qml6-module-qtquick-layouts",
	"qml6-module-qtquick-shapes", "qml6-module-qtmultimedia", "matugen",
	"python3", "go", "inotifywait", "flock",
	"git", "kreadconfig6", "kbuildsycoca6", "curl", "wl-paste", "mpv",
	"cava", "ddcutil", "qdbus6", "gdbus", "dbus-monitor", "kscreen-doctor",
	"xdg-user-dir", "flatpak",
}

var requiredPackages = []string{
	"quickshell",
	"qml6-module-qtquick-effects",
	"qml6-module-qtquick-layouts",
	"qml6-module-qtquick-shapes",
	"qml6-module-qtmultimedia",
	"python3",
	"go",
	"inotifywait",
	"flock",
	"git",
	"wl-paste",
}

var kdeRequired = []string{"kreadconfig6"}

var modules = []string{
	"qml6-module-qtquick-effects",
	"qml6-module-qtquick-layouts",
	"qml6-module-qtquick-shapes",
	"qml6-module-qtmultimedia",
}

var pythonModules = []string{}

func optionalPackages() []string {
	required := map[string]bool{}
	for _, name := range requiredPackages {
		required[name] = true
	}
	for _, name := range kdeRequired {
		required[name] = true
	}
	var result []string
	for _, name := range commandOrder {
		if !required[name] {
			result = append(result, name)
		}
	}
	return result
}

func readOSRelease(path string) map[string]string {
	result := map[string]string{}
	data, err := os.ReadFile(path)
	if err != nil {
		return result
	}
	for _, rawLine := range strings.Split(string(data), "\n") {
		line := strings.TrimSpace(rawLine)
		if line == "" || strings.HasPrefix(line, "#") || !strings.Contains(line, "=") {
			continue
		}
		parts := strings.SplitN(line, "=", 2)
		value := strings.TrimSpace(parts[1])
		value = strings.Trim(value, `"`)
		value = strings.Trim(value, `'`)
		result[strings.TrimSpace(parts[0])] = value
	}
	return result
}

func detectFamily(osRelease map[string]string, ostreeBooted bool) string {
	distroID := strings.ToLower(strings.TrimSpace(osRelease["ID"]))
	switch distroID {
	case "steamos":
		return "steamos"
	case "bazzite":
		return "bazzite"
	case "nixos":
		return "nixos"
	}
	if ostreeBooted && (distroID == "" || distroID == "fedora") {
		return "bazzite"
	}
	candidates := []string{distroID}
	for _, part := range strings.Fields(osRelease["ID_LIKE"]) {
		candidates = append(candidates, strings.ToLower(strings.TrimSpace(part)))
	}
	for _, candidate := range candidates {
		switch candidate {
		case "debian", "ubuntu", "linuxmint", "pop", "zorin":
			return "debian"
		case "arch", "manjaro", "endeavouros", "garuda", "cachyos":
			return "arch"
		case "fedora", "rhel", "centos", "nobara":
			return "fedora"
		case "sles", "sled":
			return "opensuse"
		case "gentoo":
			return "gentoo"
		case "void":
			return "void"
		case "alpine":
			return "alpine"
		}
		if strings.HasPrefix(candidate, "opensuse") {
			return "opensuse"
		}
	}
	return "unknown"
}

func packageFor(command, family string) *string {
	entry, ok := packageMap[command]
	if !ok {
		return nil
	}
	return entry[family]
}

func packagesFor(commandList []string, family string) []string {
	seen := map[string]bool{}
	result := []string{}
	for _, command := range commandList {
		name := packageFor(command, family)
		if name != nil && *name != "" && !seen[*name] {
			seen[*name] = true
			result = append(result, *name)
		}
	}
	return result
}

func jsonPayload() map[string]any {
	optional := optionalPackages()
	return map[string]any{
		"families":       families,
		"package_map":    packageMap,
		"required":       requiredPackages,
		"kde_required":   kdeRequired,
		"optional":       optional,
		"modules":        modules,
		"python_modules": pythonModules,
	}
}

func run(args []string) int {
	if len(args) == 0 {
		fmt.Fprintln(os.Stderr, "uso: caparazon-deps <json|families|package|packages|detect-family> ...")
		return 2
	}
	switch args[0] {
	case "json":
		encoder := json.NewEncoder(os.Stdout)
		encoder.SetEscapeHTML(false)
		encoder.SetIndent("", "  ")
		if err := encoder.Encode(jsonPayload()); err != nil {
			fmt.Fprintf(os.Stderr, "caparazon-deps: error: %v\n", err)
			return 1
		}
		return 0
	case "families":
		for _, family := range families {
			fmt.Println(family)
		}
		return 0
	case "required":
		for _, name := range requiredPackages {
			fmt.Println(name)
		}
		return 0
	case "kde-required":
		for _, name := range kdeRequired {
			fmt.Println(name)
		}
		return 0
	case "optional":
		for _, name := range optionalPackages() {
			fmt.Println(name)
		}
		return 0
	case "package":
		if len(args) != 3 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-deps package <comando> <familia>")
			return 2
		}
		name := packageFor(args[1], args[2])
		if name != nil {
			fmt.Println(*name)
		} else {
			fmt.Println()
		}
		return 0
	case "packages":
		if len(args) < 3 {
			fmt.Fprintln(os.Stderr, "uso: caparazon-deps packages <familia> <comando>...")
			return 2
		}
		for _, name := range packagesFor(args[2:], args[1]) {
			fmt.Println(name)
		}
		return 0
	case "detect-family":
		flags := flag.NewFlagSet("detect-family", flag.ContinueOnError)
		flags.SetOutput(os.Stderr)
		osReleasePath := flags.String("os-release", "/etc/os-release", "ruta a os-release")
		ostreeBooted := flags.Bool("ostree-booted", false, "simula /run/ostree-booted")
		if err := flags.Parse(args[1:]); err != nil {
			return 2
		}
		path := *osReleasePath
		release := readOSRelease(path)
		if _, err := os.Stat(path); err != nil {
			if _, fallbackErr := os.Stat("/usr/lib/os-release"); fallbackErr == nil && path == "/etc/os-release" {
				release = readOSRelease("/usr/lib/os-release")
			}
		}
		fmt.Println(detectFamily(release, *ostreeBooted))
		return 0
	default:
		fmt.Fprintf(os.Stderr, "caparazon-deps: orden desconocida: %s\n", args[0])
		return 2
	}
}

func main() {
	os.Exit(run(os.Args[1:]))
}
