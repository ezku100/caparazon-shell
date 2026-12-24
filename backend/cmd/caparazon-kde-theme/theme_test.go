package main

import (
	"compress/gzip"
	"io"
	"os"
	"path/filepath"
	"testing"
)

func readGzipText(t *testing.T, path string) string {
	t.Helper()
	file, err := os.Open(path)
	if err != nil {
		t.Fatalf("open %s: %v", path, err)
	}
	defer file.Close()
	reader, err := gzip.NewReader(file)
	if err != nil {
		t.Fatalf("gzip %s: %v", path, err)
	}
	defer reader.Close()
	data, err := io.ReadAll(reader)
	if err != nil {
		t.Fatalf("read %s: %v", path, err)
	}
	return string(data)
}

func TestWriteSvgTextWritesAtomicallyAndPreservesMode(t *testing.T) {
	dir := t.TempDir()
	svg := filepath.Join(dir, "panel.svg")
	if err := os.WriteFile(svg, []byte("viejo"), 0o640); err != nil {
		t.Fatalf("preparar svg: %v", err)
	}
	if err := writeSvgText(svg, "<svg>nuevo</svg>"); err != nil {
		t.Fatalf("writeSvgText svg: %v", err)
	}
	data, err := os.ReadFile(svg)
	if err != nil {
		t.Fatalf("leer svg: %v", err)
	}
	if string(data) != "<svg>nuevo</svg>" {
		t.Fatalf("contenido svg = %q", data)
	}
	info, err := os.Stat(svg)
	if err != nil {
		t.Fatalf("stat svg: %v", err)
	}
	if info.Mode().Perm() != 0o640 {
		t.Fatalf("permisos svg = %o, quiero 640", info.Mode().Perm())
	}

	svgz := filepath.Join(dir, "panel.svgz")
	if err := writeSvgText(svgz, "<svg>comprimido</svg>"); err != nil {
		t.Fatalf("writeSvgText svgz: %v", err)
	}
	if got := readGzipText(t, svgz); got != "<svg>comprimido</svg>" {
		t.Fatalf("contenido svgz = %q", got)
	}
	info, err = os.Stat(svgz)
	if err != nil {
		t.Fatalf("stat svgz: %v", err)
	}
	if info.Mode().Perm() != 0o644 {
		t.Fatalf("permisos svgz = %o, quiero 644", info.Mode().Perm())
	}

	entries, err := os.ReadDir(dir)
	if err != nil {
		t.Fatalf("readdir: %v", err)
	}
	for _, entry := range entries {
		if entry.Name() != "panel.svg" && entry.Name() != "panel.svgz" {
			t.Fatalf("quedó temporal: %s", entry.Name())
		}
	}
}
