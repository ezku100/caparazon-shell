// Sampler de espectro para el modo compacto de Música y el visualizador.
//
// Lee el FIFO raw de cava en bucle (o el stdout ASCII del shim de SteamOS) y
// escribe waves.json con los 128 niveles del frame, para que la shell los pinte
// sin tener que hablar con cava y el visualizador de fondo tenga una banda
// independiente por barra.
//
// Uso: caparazon-spectrumfeed <datadir>
package main

import (
	"bufio"
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
)

const (
	bars          = 128
	rate          = 30
	asciiMax      = 100.0
	noiseFloor    = 6
	referenceRate = 0.12
	checkSeconds  = 2.0
	idleSleep     = 20 * time.Millisecond
)

type wavePayload struct {
	Ts   float64 `json:"ts"`
	Spec []int   `json:"spec"`
}

var publishLock sync.Mutex

func normalizeInts(frame []int, reference float64) ([]int, float64) {
	if len(frame) == 0 {
		return []int{}, 0.0
	}
	peak := 0
	for _, value := range frame {
		if value > peak {
			peak = value
		}
	}
	if peak < noiseFloor {
		return make([]int, len(frame)), 0.0
	}
	if reference <= 0.0 {
		reference = float64(peak)
	} else {
		reference += (float64(peak) - reference) * referenceRate
	}
	scale := 255.0 / reference
	out := make([]int, len(frame))
	for index, value := range frame {
		scaled := int(math.RoundToEven(float64(value) * scale))
		if scaled > 255 {
			scaled = 255
		}
		if scaled < 0 {
			scaled = 0
		}
		out[index] = scaled
	}
	return out, reference
}

func normalizeBytes(frame []byte, reference float64) ([]int, float64) {
	values := make([]int, len(frame))
	for index, value := range frame {
		values[index] = int(value)
	}
	return normalizeInts(values, reference)
}

func decodeASCIIFrame(line string, count int) []int {
	text := strings.TrimSpace(line)
	if text == "" {
		return []int{}
	}
	tokens := strings.Split(text, ";")
	values := make([]int, 0, len(tokens))
	for _, token := range tokens {
		number, err := strconv.ParseFloat(strings.TrimSpace(token), 64)
		if err != nil || math.IsNaN(number) || math.IsInf(number, 0) {
			number = 0
		}
		if number < 0 {
			number = 0
		}
		if number > asciiMax {
			number = asciiMax
		}
		values = append(values, int(math.RoundToEven(number*255.0/asciiMax)))
	}
	if len(values) == 0 {
		return []int{}
	}
	total := count
	if total <= 0 {
		return values
	}
	if len(values) == total {
		return values
	}
	if len(values) < total {
		if len(values) == 1 {
			out := make([]int, total)
			for i := range out {
				out[i] = values[0]
			}
			return out
		}
		out := make([]int, 0, total)
		for i := 0; i < total; i++ {
			position := 0.0
			if total > 1 {
				position = float64(i*(len(values)-1)) / float64(total-1)
			}
			low := int(position)
			high := low + 1
			if high > len(values)-1 {
				high = len(values) - 1
			}
			fraction := position - float64(low)
			value := float64(values[low]) + (float64(values[high])-float64(values[low]))*fraction
			out = append(out, int(math.RoundToEven(value)))
		}
		return out
	}
	out := make([]int, 0, total)
	countValues := len(values)
	for i := 0; i < total; i++ {
		start := float64(i*countValues) / float64(total)
		end := float64((i+1)*countValues) / float64(total)
		totalValue := 0.0
		weight := 0.0
		k := int(start)
		for float64(k) < end {
			overlap := math.Min(end, float64(k+1)) - math.Max(start, float64(k))
			if overlap > 0 && k < countValues {
				totalValue += float64(values[k]) * overlap
				weight += overlap
			}
			k++
		}
		if weight > 0 {
			out = append(out, int(math.RoundToEven(totalValue/weight)))
		} else {
			out = append(out, 0)
		}
	}
	return out
}

func splitFrames(buffer []byte, size int) ([][]byte, []byte) {
	if size <= 0 {
		return nil, buffer
	}
	frames := make([][]byte, 0)
	for len(buffer) >= size {
		frame := make([]byte, size)
		copy(frame, buffer[:size])
		frames = append(frames, frame)
		buffer = buffer[size:]
	}
	return frames, buffer
}

func paths(datadir string) (string, string, string) {
	return filepath.Join(datadir, "cava.conf"),
		filepath.Join(datadir, "cava.fifo"),
		filepath.Join(datadir, "waves.json")
}

func cavaConfig(fifo string) string {
	return fmt.Sprintf("[general]\nframerate = %d\nbars = %d\n"+
		"autosens = 1\nsensitivity = 100\n"+
		"lower_cutoff_freq = 40\nhigher_cutoff_freq = 16000\n"+
		"sleep_timer = 3\n"+
		"[output]\nmethod = raw\nchannels = mono\n"+
		"mono_option = average\n"+
		"raw_target = %s\n"+
		"data_format = binary\nbit_format = 8bit\n"+
		"[smoothing]\nmonstercat = 0\nwaves = 0\nnoise_reduction = 40\n",
		rate, bars, fifo)
}

func processCmdline(pid int) string {
	data, err := os.ReadFile(fmt.Sprintf("/proc/%d/cmdline", pid))
	if err != nil {
		return ""
	}
	parts := bytes.Split(data, []byte{0})
	args := make([]string, 0, len(parts))
	for _, part := range parts {
		if len(part) == 0 {
			continue
		}
		args = append(args, string(part))
	}
	return strings.Join(args, " ")
}

func pidsMatching(pattern string) []int {
	if pattern == "" {
		return nil
	}
	entries, err := os.ReadDir("/proc")
	if err != nil {
		return nil
	}
	me := os.Getpid()
	found := make([]int, 0)
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		pid, err := strconv.Atoi(entry.Name())
		if err != nil || pid <= 0 || pid == me {
			continue
		}
		if strings.Contains(processCmdline(pid), pattern) {
			found = append(found, pid)
		}
	}
	return found
}

func running(pattern string) []int {
	return pidsMatching(pattern)
}

func publish(waves string, spec []int) {
	publishLock.Lock()
	defer publishLock.Unlock()
	payload := wavePayload{
		Ts:   float64(time.Now().UnixNano()) / 1e9,
		Spec: spec,
	}
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if err := encoder.Encode(payload); err != nil {
		return
	}
	data := bytes.TrimSuffix(buffer.Bytes(), []byte("\n"))
	if err := os.WriteFile(waves+".tmp", data, 0o644); err != nil {
		return
	}
	_ = os.Rename(waves+".tmp", waves)
}

type cavaProc struct {
	cmd    *exec.Cmd
	stdout io.ReadCloser
	done   chan struct{}
}

func (proc *cavaProc) alive() bool {
	if proc == nil || proc.cmd == nil || proc.cmd.Process == nil {
		return false
	}
	select {
	case <-proc.done:
		return false
	default:
		return true
	}
}

func (proc *cavaProc) terminate() {
	if proc == nil || proc.cmd == nil || proc.cmd.Process == nil {
		return
	}
	_ = proc.cmd.Process.Signal(syscall.SIGTERM)
}

func readASCIICava(stream io.Reader, waves string) {
	if stream == nil {
		return
	}
	reader := bufio.NewReader(stream)
	reference := 0.0
	for {
		line, err := reader.ReadString('\n')
		if len(line) > 0 {
			cleaned := strings.TrimSpace(line)
			if cleaned != "" && strings.Contains(cleaned, ";") {
				values := decodeASCIIFrame(cleaned, bars)
				if len(values) > 0 {
					spec, nextReference := normalizeInts(values, reference)
					reference = nextReference
					publish(waves, spec)
				}
			}
		}
		if err != nil {
			return
		}
	}
}

func ensureCava(conf, fifo, waves string) *cavaProc {
	pattern := "cava -p " + conf
	for _, pid := range running(pattern) {
		_ = syscall.Kill(pid, syscall.SIGTERM)
	}
	_ = os.MkdirAll(filepath.Dir(conf), 0o755)
	_ = os.WriteFile(conf, []byte(cavaConfig(fifo)), 0o644)
	if _, err := os.Stat(fifo); errors.Is(err, os.ErrNotExist) {
		_ = syscall.Mkfifo(fifo, 0o666)
	}
	readEnd, writeEnd, err := os.Pipe()
	if err != nil {
		return nil
	}
	cmd := exec.Command("cava", "-p", conf)
	cmd.Stdout = writeEnd
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true}
	if err := cmd.Start(); err != nil {
		_ = readEnd.Close()
		_ = writeEnd.Close()
		return nil
	}
	_ = writeEnd.Close()
	proc := &cavaProc{cmd: cmd, stdout: readEnd, done: make(chan struct{})}
	go func() {
		_ = cmd.Wait()
		close(proc.done)
	}()
	go func() {
		defer readEnd.Close()
		readASCIICava(readEnd, waves)
	}()
	return proc
}

func readChunk(fd int) []byte {
	buffer := make([]byte, 4096)
	n, err := syscall.Read(fd, buffer)
	if err != nil {
		if errors.Is(err, syscall.EAGAIN) || errors.Is(err, syscall.EWOULDBLOCK) || errors.Is(err, syscall.EINTR) {
			return nil
		}
		return nil
	}
	if n <= 0 {
		return nil
	}
	return buffer[:n]
}

func runSampler(datadir string) {
	conf, fifo, waves := paths(datadir)
	_ = os.MkdirAll(datadir, 0o755)
	if len(running("caparazon-spectrumfeed "+datadir)) > 0 {
		return
	}

	proc := ensureCava(conf, fifo, waves)
	fd, err := syscall.Open(fifo, syscall.O_RDONLY|syscall.O_NONBLOCK, 0)
	if err != nil {
		if proc != nil {
			proc.terminate()
		}
		return
	}
	defer syscall.Close(fd)

	signals := make(chan os.Signal, 1)
	signal.Notify(signals, syscall.SIGTERM, syscall.SIGINT)
	defer signal.Stop(signals)

	buffer := make([]byte, 0)
	reference := 0.0
	lastCheck := 0.0
	for {
		select {
		case <-signals:
			if proc != nil {
				proc.terminate()
			}
			return
		default:
		}
		chunk := readChunk(fd)
		if len(chunk) > 0 {
			buffer = append(buffer, chunk...)
			var frames [][]byte
			frames, buffer = splitFrames(buffer, bars)
			for _, frame := range frames {
				var spec []int
				spec, reference = normalizeBytes(frame, reference)
				publish(waves, spec)
			}
			continue
		}
		now := float64(time.Now().UnixNano()) / 1e9
		if now-lastCheck >= checkSeconds {
			lastCheck = now
			dead := !proc.alive()
			if dead || len(running("cava -p "+conf)) == 0 {
				if proc != nil && proc.alive() {
					proc.terminate()
				}
				proc = ensureCava(conf, fifo, waves)
			}
		}
		time.Sleep(idleSleep)
	}
}

func encodeCompact(payload interface{}) string {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if err := encoder.Encode(payload); err != nil {
		return ""
	}
	return strings.TrimSuffix(buffer.String(), "\n")
}

func main() {
	args := os.Args[1:]
	if len(args) == 0 {
		os.Exit(2)
	}
	switch args[0] {
	case "--cava-config":
		if len(args) < 2 {
			os.Exit(2)
		}
		os.Stdout.WriteString(cavaConfig(args[1]))
	case "--paths":
		if len(args) < 2 {
			os.Exit(2)
		}
		conf, fifo, waves := paths(args[1])
		fmt.Println(encodeCompact(map[string]string{
			"conf": conf, "fifo": fifo, "waves": waves,
			"wave": wavePath(args[1]),
		}))
	case "--wave":
		if len(args) < 2 {
			os.Exit(2)
		}
		runWaveCapture(args[1])
	case "--decode-ascii":
		if len(args) < 3 {
			os.Exit(2)
		}
		count, err := strconv.Atoi(args[1])
		if err != nil {
			os.Exit(2)
		}
		fmt.Println(encodeCompact(decodeASCIIFrame(args[2], count)))
	case "--normalize":
		data, err := io.ReadAll(os.Stdin)
		if err != nil {
			os.Exit(1)
		}
		var request struct {
			Frame     []int   `json:"frame"`
			Reference float64 `json:"reference"`
		}
		if err := json.Unmarshal(data, &request); err != nil {
			os.Exit(1)
		}
		frame, reference := normalizeInts(request.Frame, request.Reference)
		fmt.Println(encodeCompact(struct {
			Frame     []int   `json:"frame"`
			Reference float64 `json:"reference"`
		}{Frame: frame, Reference: reference}))
	case "--split-frames":
		if len(args) < 2 {
			os.Exit(2)
		}
		size, err := strconv.Atoi(args[1])
		if err != nil {
			os.Exit(2)
		}
		data, err := io.ReadAll(os.Stdin)
		if err != nil {
			os.Exit(1)
		}
		frames, rest := splitFrames(data, size)
		encodedFrames := make([][]int, 0, len(frames))
		for _, frame := range frames {
			values := make([]int, len(frame))
			for index, value := range frame {
				values[index] = int(value)
			}
			encodedFrames = append(encodedFrames, values)
		}
		encodedRest := make([]int, len(rest))
		for index, value := range rest {
			encodedRest[index] = int(value)
		}
		fmt.Println(encodeCompact(map[string]interface{}{
			"frames": encodedFrames, "rest": encodedRest,
		}))
	default:
		// Compatibilidad con el CLI original: el primer argumento es el
		// datadir aunque exista un proceso previo o se pase desde QML.
		runSampler(args[0])
	}
}
