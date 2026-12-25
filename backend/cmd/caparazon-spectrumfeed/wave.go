package main

// Captura de forma de onda del monitor de audio para el estilo `line` del
// visualizador de fondo.
//
// Ryoku captura la onda con pw-record y la entrega por su plugin WaveCapture;
// Caparazón no tiene plugin de Quickshell, así que el mismo trabajo vive aquí,
// como subcomando del backend Go:
//
//	caparazon-spectrumfeed --wave <datadir>
//
// Resuelve el monitor del sink predeterminado con pactl, graba PCM s16 mono a
// 48 kHz con pw-record (o parec como respaldo) y publica wave.json de forma
// atómica con 220 muestras -1..1 por frame (ventana de 1600, salto de 800, 60
// fps). En silencio publica una línea plana y marca silent=true.

import (
	"bytes"
	"context"
	"encoding/binary"
	"encoding/json"
	"io"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"strings"
	"sync"
	"syscall"
	"time"
)

const (
	waveRate       = 48000
	waveWindow     = 1600
	wavePoints     = 220
	waveHop        = 800
	waveStaleAfter = 300 * time.Millisecond
	waveSilentHold = time.Second
)

type waveFramePayload struct {
	Ts      float64   `json:"ts"`
	Samples []float64 `json:"samples"`
	Silent  bool      `json:"silent"`
}

var wavePublishLock sync.Mutex

func wavePath(datadir string) string {
	return filepath.Join(datadir, "wave.json")
}

type waveWriter struct {
	path      string
	flat      []float64
	silent    bool
	published bool
}

func newWaveWriter(path string) *waveWriter {
	return &waveWriter{
		path:   path,
		flat:   make([]float64, wavePoints),
		silent: true,
	}
}

func (writer *waveWriter) publish(samples []float64, silent bool) {
	wavePublishLock.Lock()
	defer wavePublishLock.Unlock()

	if len(samples) != wavePoints {
		samples = writer.flat
		silent = true
	}
	payload := waveFramePayload{
		Ts:      float64(time.Now().UnixNano()) / 1e9,
		Samples: samples,
		Silent:  silent,
	}
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if err := encoder.Encode(payload); err != nil {
		return
	}
	data := bytes.TrimSuffix(buffer.Bytes(), []byte("\n"))
	if err := os.WriteFile(writer.path+".tmp", data, 0o644); err != nil {
		return
	}
	_ = os.Rename(writer.path+".tmp", writer.path)
	writer.silent = silent
	writer.published = true
}

func (writer *waveWriter) publishFlat() {
	if !writer.silent || !writer.published {
		writer.publish(writer.flat, true)
	}
}

// Refresca la marca de tiempo de la línea plana sin reescribir si no cambió.
func (writer *waveWriter) touchFlat() {
	if writer.silent {
		writer.publish(writer.flat, true)
	}
}

func resolveWaveTarget(ctx context.Context) string {
	output, err := pactlOutput(ctx, "get-default-sink")
	if err != nil {
		return ""
	}
	sink := strings.TrimSpace(output)
	if sink == "" {
		return ""
	}
	listing, err := pactlOutput(ctx, "list", "short", "sources")
	if err != nil {
		return ""
	}
	wanted := sink + ".monitor"
	fallback := ""
	for _, line := range strings.Split(listing, "\n") {
		fields := strings.Fields(line)
		if len(fields) < 2 || !strings.HasSuffix(fields[1], ".monitor") {
			continue
		}
		if fallback == "" {
			fallback = fields[1]
		}
		if fields[1] == wanted {
			return wanted
		}
	}
	return fallback
}

func pactlOutput(ctx context.Context, args ...string) (string, error) {
	callCtx, cancel := context.WithTimeout(ctx, 2*time.Second)
	defer cancel()
	output, err := exec.CommandContext(callCtx, "pactl", args...).Output()
	if err != nil {
		return "", err
	}
	return string(output), nil
}

func waveCommand(target string) (string, []string) {
	if _, err := exec.LookPath("pw-record"); err == nil {
		return "pw-record", []string{
			"--target", target,
			"--rate", "48000",
			"--channels", "1",
			"--format", "s16",
			"--raw", "-",
		}
	}
	return "parec", []string{
		"--device", target,
		"--format", "s16le",
		"--rate", "48000",
		"--channels", "1",
	}
}

// foldPCMWindow recorta 220 puntos de una ventana de 1600 muestras s16le.
func foldPCMWindow(pcm []byte) ([]float64, int) {
	step := waveWindow / wavePoints
	if step < 1 {
		step = 1
	}
	samples := make([]float64, 0, wavePoints)
	peak := 0
	for index := 0; index < waveWindow && len(samples) < wavePoints; index += step {
		offset := index * 2
		if offset+1 >= len(pcm) {
			break
		}
		sample := int16(binary.LittleEndian.Uint16(pcm[offset : offset+2]))
		value := int(sample)
		if value < 0 {
			value = -value
		}
		if value > peak {
			peak = value
		}
		samples = append(samples, float64(sample)/32768.0)
	}
	for len(samples) < wavePoints {
		samples = append(samples, 0)
	}
	return samples, peak
}

func consumeWave(ctx context.Context, stdout io.Reader, writer *waveWriter) {
	buffer := make([]byte, 0, 8192)
	pending := make(chan []byte, 8)
	go func() {
		defer close(pending)
		chunk := make([]byte, 4096)
		for {
			n, err := stdout.Read(chunk)
			if n > 0 {
				copied := make([]byte, n)
				copy(copied, chunk[:n])
				select {
				case pending <- copied:
				case <-ctx.Done():
					return
				}
			}
			if err != nil {
				return
			}
		}
	}()

	lastFrame := time.Now()
	lastNonSilent := time.Now()
	silent := true
	staleTicker := time.NewTicker(120 * time.Millisecond)
	defer staleTicker.Stop()
	flatTicker := time.NewTicker(250 * time.Millisecond)
	defer flatTicker.Stop()

	process := func() {
		windowBytes := waveWindow * 2
		hopBytes := waveHop * 2
		offset := 0
		for len(buffer)-offset >= windowBytes {
			samples, peak := foldPCMWindow(buffer[offset : offset+windowBytes])
			now := time.Now()
			lastFrame = now
			if peak > 1 {
				lastNonSilent = now
				silent = false
				writer.publish(samples, false)
			} else if now.Sub(lastNonSilent) >= waveSilentHold {
				if !silent {
					silent = true
				}
				writer.publishFlat()
			} else {
				silent = false
				writer.publish(samples, false)
			}
			offset += hopBytes
		}
		if offset > 0 {
			remaining := len(buffer) - offset
			copy(buffer, buffer[offset:])
			buffer = buffer[:remaining]
		}
	}

	for {
		select {
		case <-ctx.Done():
			writer.publishFlat()
			return
		case chunk, ok := <-pending:
			if !ok {
				writer.publishFlat()
				return
			}
			buffer = append(buffer, chunk...)
			process()
		case <-staleTicker.C:
			if time.Since(lastFrame) > waveStaleAfter {
				silent = true
				writer.publishFlat()
			}
		case <-flatTicker.C:
			if silent {
				writer.touchFlat()
			}
		}
	}
}

func sleepContext(ctx context.Context, delay time.Duration) bool {
	timer := time.NewTimer(delay)
	defer timer.Stop()
	select {
	case <-ctx.Done():
		return false
	case <-timer.C:
		return true
	}
}

func runWaveCapture(datadir string) {
	pattern := "caparazon-spectrumfeed --wave " + datadir
	if len(running(pattern)) > 0 {
		return
	}
	_ = os.MkdirAll(datadir, 0o755)

	ctx, stop := signal.NotifyContext(context.Background(),
		syscall.SIGTERM, syscall.SIGINT)
	defer stop()

	writer := newWaveWriter(wavePath(datadir))
	writer.publish(writer.flat, true)

	for {
		if ctx.Err() != nil {
			writer.publishFlat()
			return
		}
		target := resolveWaveTarget(ctx)
		if target == "" {
			if !sleepContext(ctx, time.Second) {
				writer.publishFlat()
				return
			}
			continue
		}

		program, args := waveCommand(target)
		cmd := exec.CommandContext(ctx, program, args...)
		cmd.Stderr = io.Discard
		stdout, err := cmd.StdoutPipe()
		if err != nil {
			if !sleepContext(ctx, time.Second) {
				writer.publishFlat()
				return
			}
			continue
		}
		if err := cmd.Start(); err != nil {
			if !sleepContext(ctx, time.Second) {
				writer.publishFlat()
				return
			}
			continue
		}
		consumeWave(ctx, stdout, writer)
		_ = cmd.Wait()
		writer.publishFlat()
		if ctx.Err() != nil {
			return
		}
		if !sleepContext(ctx, time.Second) {
			return
		}
	}
}
