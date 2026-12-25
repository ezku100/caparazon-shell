package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"os"
	"strings"
)

func printWarning(format string, args ...any) {
	fmt.Fprintf(os.Stderr, format+"\n", args...)
}

func envFromOS() map[string]string {
	result := make(map[string]string)
	for _, entry := range os.Environ() {
		parts := strings.SplitN(entry, "=", 2)
		if len(parts) == 2 {
			result[parts[0]] = parts[1]
		}
	}
	return result
}

func writeJSON(value any, indent string) error {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if indent != "" {
		encoder.SetIndent("", indent)
	}
	if err := encoder.Encode(value); err != nil {
		return err
	}
	_, err := os.Stdout.Write(buffer.Bytes())
	return err
}

func containsString(values []string, target string) bool {
	for _, value := range values {
		if value == target {
			return true
		}
	}
	return false
}

func run() int {
	flags := flag.NewFlagSet("kde-theme-sync.py", flag.ContinueOnError)
	flags.SetOutput(os.Stderr)
	install := flags.Bool("install", false, "instala el paquete de tema global, Plasma, Aurorae y esquemas")
	syncFlag := flags.Bool("sync", false, "regenera Caparazón.colors desde la paleta activa de Caparazón")
	uninstall := flags.Bool("uninstall", false, "elimina los archivos del tema instalados en XDG_DATA_HOME")
	printConfig := flags.Bool("print-config", false, "imprime en JSON la configuración efectiva sin escribir nada")
	apply := flags.Bool("apply", false, "aplica el tema con las herramientas estándar de Plasma si están disponibles")
	noApply := flags.Bool("no-apply", false, "no ejecuta herramientas externas de Plasma")
	variant := flags.String("variant", "caparazon", "variante del tema global a aplicar (caparazon, light o perla)")
	paletteExplicit := flags.String("palette", "", "ruta explícita a un JSON de paleta de Caparazón")
	style := flags.String("style", "", "fuerza el estilo de paleta (material, oled, perla, ghost, mamba-negra)")
	paletteSource := flags.String("palette-source", "", "fuerza la fuente de paleta (accent o wallpaper)")
	flags.Usage = func() {
		fmt.Fprintf(os.Stderr, "Uso: kde-theme-sync.py [opciones]\n\n")
		flags.PrintDefaults()
	}
	if err := flags.Parse(os.Args[1:]); err != nil {
		if errors.Is(err, flag.ErrHelp) {
			return 0
		}
		return 2
	}
	if !containsString(variantOrder, *variant) {
		printWarning("kde-theme-sync.py: error: argumento --variant: opción no válida: '%s' (elija entre %s)", *variant, strings.Join(variantOrder, ", "))
		return 2
	}
	if *style != "" && !containsString(styleKeys, *style) {
		printWarning("kde-theme-sync.py: error: argumento --style: opción no válida: '%s' (elija entre %s)", *style, strings.Join(styleKeys, ", "))
		return 2
	}
	if *paletteSource != "" && *paletteSource != "accent" && *paletteSource != "wallpaper" {
		printWarning("kde-theme-sync.py: error: argumento --palette-source: opción no válida: '%s'", *paletteSource)
		return 2
	}

	env := envFromOS()
	dataHome := envDataHome(env)
	configHome := envConfigHome(env)

	var runErr error
	exitCode := 0
	func() {
		defer func() {
			if recovered := recover(); recovered != nil {
				runErr = fmt.Errorf("%v", recovered)
			}
		}()

		if *printConfig {
			payload, err := printConfigPayload(env, *variant, *paletteExplicit, *style, *paletteSource)
			if err != nil {
				runErr = asKdeError(err)
				return
			}
			if err := writeJSON(payload, "  "); err != nil {
				runErr = asKdeError(err)
				return
			}
			return
		}

		didSomething := false

		if *uninstall {
			removed := uninstallAssets(dataHome)
			_ = didSomething
			fmt.Printf("kde-theme-sync: desinstalados %d elementos\n", len(removed))
			if *install || *syncFlag || *apply {
				fmt.Fprintln(os.Stderr, "kde-theme-sync: --uninstall tiene prioridad; se omite el resto")
			}
			return
		}

		if *install {
			if err := installAssets(dataHome, env); err != nil {
				runErr = asKdeError(err)
				return
			}
			didSomething = true
			fmt.Printf("kde-theme-sync: tema Caparazón instalado en %s\n", dataHome)
		}

		var syncPalette map[string]string
		if *syncFlag || *install {
			palette, _, err := resolveActivePalette(env, *paletteExplicit, *style, *paletteSource, "caparazon")
			if err != nil {
				runErr = asKdeError(err)
				return
			}
			syncPalette = palette
		}

		if *syncFlag && !*install {
			written, err := syncColorScheme(dataHome, syncPalette)
			if err != nil {
				runErr = asKdeError(err)
				return
			}
			if _, err := syncKdeglobalsColors(configHome, syncPalette); err != nil {
				runErr = asKdeError(err)
				return
			}
			if _, err := syncAppTheme(configHome, syncPalette, "caparazon"); err != nil {
				runErr = asKdeError(err)
				return
			}
			didSomething = true
			if len(written) > 0 {
				fmt.Printf("kde-theme-sync: esquema Caparazón sincronizado en %s\n", written[0])
			}
		} else if *install && syncPalette != nil {
			if _, err := syncColorScheme(dataHome, syncPalette); err != nil {
				runErr = asKdeError(err)
				return
			}
			if _, err := syncKdeglobalsColors(configHome, syncPalette); err != nil {
				runErr = asKdeError(err)
				return
			}
			if _, err := syncAppTheme(configHome, syncPalette, "caparazon"); err != nil {
				runErr = asKdeError(err)
				return
			}
		}

		if *apply {
			applyPalette, _, err := resolveVariantPalette(env, *variant, *paletteExplicit, *style, *paletteSource)
			if err != nil {
				runErr = asKdeError(err)
				return
			}
			executed, err := applyTheme(dataHome, configHome, env, *variant, applyPalette, *noApply)
			if err != nil {
				runErr = asKdeError(err)
				return
			}
			didSomething = true
			fmt.Printf("kde-theme-sync: tema %s aplicado (%d acciones)\n", variants[*variant].LookAndFeel, len(executed))
		}

		if !didSomething {
			payload, err := printConfigPayload(env, *variant, *paletteExplicit, *style, *paletteSource)
			if err != nil {
				runErr = asKdeError(err)
				return
			}
			if err := writeJSON(payload, "  "); err != nil {
				runErr = asKdeError(err)
				return
			}
		}
	}()

	if runErr != nil {
		if isKdeThemeError(runErr) {
			fmt.Fprintf(os.Stderr, "kde-theme-sync: error: %s\n", runErr.Error())
			return 1
		}
		fmt.Fprintf(os.Stderr, "kde-theme-sync: error: %s\n", runErr.Error())
		return 1
	}
	return exitCode
}

func main() {
	os.Exit(run())
}
