package main

import (
	"os"

	"caparazon/backend/internal/wallpaper"
)

func main() {
	os.Exit(wallpaper.RunCLI(os.Args[1:]))
}
