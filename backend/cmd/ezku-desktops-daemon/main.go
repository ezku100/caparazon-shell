// ezku-desktops-daemon — puente mínimo KWin → shell en Go.
//
// Escucha org.ezku.Desktops en el bus de sesión (métodos PushState y
// GetState), guarda ~/.cache/ezku-desktops.json con la marca del arranque y
// sirve el estado en formato de líneas. Usa sólo la biblioteca estándar.
package main

import (
	"bufio"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

const (
	busName = "org.ezku.Desktops"
	objPath = "/Desktops"
	iface   = "org.ezku.Desktops"
)

type daemonState struct {
	Current           any
	Desktops          []map[string]any
	Occupied          []string
	Active            map[string]string
	Windows           []any
	PerOutput         map[string]string
	FocusedScreen     string
	OccupiedPerOutput map[string][]string
}

func newState() *daemonState {
	return &daemonState{
		Current:           nil,
		Desktops:          []map[string]any{},
		Occupied:          []string{},
		Active:            map[string]string{},
		Windows:           []any{},
		PerOutput:         map[string]string{},
		FocusedScreen:     "",
		OccupiedPerOutput: map[string][]string{},
	}
}

func home() string {
	if value := os.Getenv("HOME"); value != "" {
		return value
	}
	if value, err := os.UserHomeDir(); err == nil {
		return value
	}
	return "/"
}

func cachePath() string {
	return filepath.Join(home(), ".cache", "ezku-desktops.json")
}

func bootID() string {
	raw, err := os.ReadFile("/proc/sys/kernel/random/boot_id")
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(raw))
}

func stateToMap(state *daemonState) map[string]any {
	payload := map[string]any{
		"bootId":            bootID(),
		"current":           state.Current,
		"desktops":          state.Desktops,
		"occupied":          state.Occupied,
		"active":            state.Active,
		"windows":           state.Windows,
		"perOutput":         state.PerOutput,
		"focusedScreen":     state.FocusedScreen,
		"occupiedPerOutput": state.OccupiedPerOutput,
	}
	return payload
}

// atomicWriteFile escribe con un temporal único en el mismo directorio y
// rename atómico. Antes se usaba un .tmp fijo: dos escrituras concurrentes
// podían pisarse y dejar el JSON truncado.
func atomicWriteFile(path string, data []byte, mode os.FileMode) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(filepath.Dir(path), "."+filepath.Base(path)+".*.tmp")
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
	if err := os.Chmod(tmpName, mode); err != nil {
		return err
	}
	if err := os.Rename(tmpName, path); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func (state *daemonState) save() {
	raw, err := json.Marshal(stateToMap(state))
	if err != nil {
		return
	}
	_ = atomicWriteFile(cachePath(), raw, 0o644)
}

func (state *daemonState) load() {
	raw, err := os.ReadFile(cachePath())
	if err != nil {
		return
	}
	var data map[string]any
	if json.Unmarshal(raw, &data) != nil || data == nil {
		return
	}
	cachedBoot, _ := data["bootId"].(string)
	if cachedBoot != bootID() {
		delete(data, "windows")
		delete(data, "active")
	}
	if list, ok := data["desktops"].([]any); ok {
		state.Desktops = make([]map[string]any, 0, len(list))
		for _, item := range list {
			if entry, ok := item.(map[string]any); ok {
				state.Desktops = append(state.Desktops, entry)
			}
		}
	}
	if data["current"] != nil {
		state.Current = data["current"]
	}
	if list, ok := data["occupied"].([]any); ok {
		state.Occupied = make([]string, 0, len(list))
		for _, item := range list {
			if text, ok := item.(string); ok {
				state.Occupied = append(state.Occupied, text)
			}
		}
	}
	if active, ok := data["active"].(map[string]any); ok {
		state.Active = map[string]string{}
		for _, key := range []string{"caption", "class", "uuid", "name"} {
			if value, ok := active[key].(string); ok {
				state.Active[key] = value
			}
		}
	}
	if windows, ok := data["windows"].([]any); ok {
		state.Windows = windows
	}
	if perOutput, ok := data["perOutput"].(map[string]any); ok {
		state.PerOutput = map[string]string{}
		for k, v := range perOutput {
			if text, ok := v.(string); ok {
				state.PerOutput[k] = text
			}
		}
	}
	if focused, ok := data["focusedScreen"].(string); ok {
		state.FocusedScreen = focused
	}
	if occPerOutput, ok := data["occupiedPerOutput"].(map[string]any); ok {
		state.OccupiedPerOutput = map[string][]string{}
		for k, v := range occPerOutput {
			if list, ok := v.([]any); ok {
				items := []string{}
				for _, item := range list {
					if text, ok := item.(string); ok {
						items = append(items, text)
					}
				}
				state.OccupiedPerOutput[k] = items
			}
		}
	}
}

// --- nombres de aplicaciones ------------------------------------------------

var appNameCache = map[string]string{}

type desktopEntry struct {
	id             string
	name           string
	startupWMClass string
	lowerID        string
}

var desktopEntries []desktopEntry

func loadDesktopEntries() {
	if desktopEntries != nil {
		return
	}
	desktopEntries = []desktopEntry{}
	dataDirs := os.Getenv("XDG_DATA_DIRS")
	if dataDirs == "" {
		dataDirs = "/usr/local/share:/usr/share"
	}
	roots := []string{}
	for _, dir := range strings.Split(dataDirs, ":") {
		if dir != "" {
			roots = append(roots, filepath.Join(dir, "applications"))
		}
	}
	dataHome := os.Getenv("XDG_DATA_HOME")
	if dataHome == "" {
		dataHome = filepath.Join(home(), ".local", "share")
	}
	roots = append([]string{filepath.Join(dataHome, "applications")}, roots...)
	for _, root := range roots {
		entries, err := os.ReadDir(root)
		if err != nil {
			continue
		}
		for _, entry := range entries {
			if entry.IsDir() || !strings.HasSuffix(entry.Name(), ".desktop") {
				continue
			}
			raw, err := os.ReadFile(filepath.Join(root, entry.Name()))
			if err != nil {
				continue
			}
			name := ""
			wmClass := ""
			for _, line := range strings.Split(string(raw), "\n") {
				trimmed := strings.TrimSpace(line)
				if strings.HasPrefix(trimmed, "Name=") && name == "" {
					name = strings.TrimSpace(strings.TrimPrefix(trimmed, "Name="))
				}
				if strings.HasPrefix(trimmed, "StartupWMClass=") {
					wmClass = strings.TrimSpace(strings.TrimPrefix(trimmed, "StartupWMClass="))
				}
			}
			id := strings.TrimSuffix(entry.Name(), ".desktop")
			desktopEntries = append(desktopEntries, desktopEntry{
				id: id, name: name, startupWMClass: wmClass, lowerID: strings.ToLower(id),
			})
		}
	}
}

func appName(wmClass string) string {
	key := strings.ToLower(strings.TrimSpace(wmClass))
	if key == "" {
		return ""
	}
	if name, ok := appNameCache[key]; ok {
		return name
	}
	loadDesktopEntries()
	name := ""
	for _, entry := range desktopEntries {
		if strings.ToLower(entry.startupWMClass) == key && entry.name != "" {
			name = entry.name
			break
		}
	}
	if name == "" {
		for _, entry := range desktopEntries {
			last := entry.lowerID
			if index := strings.LastIndex(last, "."); index >= 0 {
				last = last[index+1:]
			}
			if (entry.lowerID == key || last == key) && entry.name != "" {
				name = entry.name
				break
			}
		}
	}
	if name == "" {
		for _, entry := range desktopEntries {
			wm := strings.ToLower(entry.startupWMClass)
			last := entry.lowerID
			if index := strings.LastIndex(last, "."); index >= 0 {
				last = last[index+1:]
			}
			if ((wm != "" && (strings.Contains(wm, key) || strings.Contains(key, wm))) ||
				(entry.lowerID != "" && (strings.Contains(entry.lowerID, key) || strings.Contains(key, entry.lowerID))) ||
				(last != "" && (strings.Contains(last, key) || strings.Contains(key, last)))) && entry.name != "" {
				name = entry.name
				break
			}
		}
	}
	if name == "" {
		if len(key) > 0 {
			name = strings.ToUpper(key[:1]) + key[1:]
		}
	} else if name == strings.ToLower(name) && !strings.Contains(name, " ") {
		name = strings.ToUpper(name[:1]) + name[1:]
	}
	appNameCache[key] = name
	return name
}

func assetsVersion() int {
	root := filepath.Join(home(), ".local", "share", "noctalia", "plugins", "pacman-desktops", "assets")
	entries, err := os.ReadDir(root)
	if err != nil {
		return 0
	}
	best := 0
	for _, entry := range entries {
		name := entry.Name()
		if strings.HasPrefix(name, "v") {
			if value, err := strconv.Atoi(name[1:]); err == nil && value > best {
				best = value
			}
		}
	}
	return best
}

func (state *daemonState) formatLines() string {
	current := ""
	if state.Current != nil {
		current = fmt.Sprint(state.Current)
	}
	lines := []string{
		"current=" + current,
		fmt.Sprintf("assets_v=%d", assetsVersion()),
		"active_caption=" + state.Active["caption"],
		"active_class=" + state.Active["class"],
		"active_uuid=" + state.Active["uuid"],
		"active_name=" + state.Active["name"],
	}
	occupiedSet := map[string]bool{}
	for _, id := range state.Occupied {
		occupiedSet[id] = true
	}
	for _, desktop := range state.Desktops {
		pos := 0
		if value, ok := desktop["pos"].(float64); ok {
			pos = int(value)
		}
		id := stringify(desktop["id"])
		name := stringify(desktop["name"])
		occ := 0
		if occupiedSet[id] {
			occ = 1
		}
		lines = append(lines, fmt.Sprintf("%d\t%s\t%s\t%d", pos, id, name, occ))
	}
	return strings.Join(lines, "\n")
}

func stringify(value any) string {
	if value == nil {
		return ""
	}
	if text, ok := value.(string); ok {
		return text
	}
	return fmt.Sprint(value)
}

func truncate(value string, limit int) string {
	if len(value) > limit {
		return value[:limit]
	}
	return value
}

func (state *daemonState) pushState(raw string) {
	var data map[string]any
	if json.Unmarshal([]byte(raw), &data) != nil || data == nil {
		return
	}
	if desktops, ok := data["desktops"].([]any); ok {
		max := len(desktops)
		if max > 24 {
			max = 24
		}
		state.Desktops = state.Desktops[:0]
		for _, item := range desktops[:max] {
			if entry, ok := item.(map[string]any); ok {
				state.Desktops = append(state.Desktops, entry)
			}
		}
	}
	if current, ok := data["current"]; ok {
		state.Current = current
	}
	if occupied, ok := data["occupied"].([]any); ok {
		max := len(occupied)
		if max > 24 {
			max = 24
		}
		state.Occupied = state.Occupied[:0]
		for _, item := range occupied[:max] {
			if text, ok := item.(string); ok {
				state.Occupied = append(state.Occupied, text)
			}
		}
	}
	if windows, ok := data["windows"].([]any); ok {
		max := len(windows)
		if max > 64 {
			max = 64
		}
		state.Windows = append([]any{}, windows[:max]...)
	}
	if active, ok := data["active"].(map[string]any); ok {
		class := truncate(stringify(active["class"]), 128)
		state.Active = map[string]string{
			"caption": truncate(stringify(active["caption"]), 256),
			"class":   class,
			"uuid":    truncate(stringify(active["uuid"]), 64),
			"name":    truncate(appName(class), 128),
		}
	}
	if perOutput, ok := data["perOutput"].(map[string]any); ok {
		state.PerOutput = map[string]string{}
		for k, v := range perOutput {
			if text, ok := v.(string); ok {
				state.PerOutput[k] = text
			}
		}
	}
	if focused, ok := data["focusedScreen"]; ok {
		state.FocusedScreen = truncate(stringify(focused), 128)
	}
	if occPerOutput, ok := data["occupiedPerOutput"].(map[string]any); ok {
		state.OccupiedPerOutput = map[string][]string{}
		for k, v := range occPerOutput {
			if list, ok := v.([]any); ok {
				max := len(list)
				if max > 24 {
					max = 24
				}
				items := []string{}
				for _, item := range list[:max] {
					if text, ok := item.(string); ok {
						items = append(items, text)
					}
				}
				state.OccupiedPerOutput[k] = items
			}
		}
	}
	state.save()
}

// --- D-Bus mínimo -----------------------------------------------------------

const (
	typeMethodCall   = 1
	typeMethodReturn = 2
	typeError        = 3
	flagNoReply      = 0x1
)

type dbusMessage struct {
	Type        byte
	Flags       byte
	Serial      uint32
	ReplySerial uint32
	Path        string
	Interface   string
	Member      string
	Signature   string
	Destination string
	Sender      string
	Body        []byte
}

func align(offset, alignment int) int {
	return (offset + alignment - 1) / alignment * alignment
}

func parseStringAt(data []byte, offset int) (string, int, bool) {
	offset = align(offset, 4)
	if offset+4 > len(data) {
		return "", offset, false
	}
	length := int(binary.LittleEndian.Uint32(data[offset : offset+4]))
	offset += 4
	if offset+length+1 > len(data) {
		return "", offset, false
	}
	return string(data[offset : offset+length]), offset + length + 1, true
}

type dbusReader struct {
	reader *bufio.Reader
	conn   net.Conn
	serial uint32
}

func (d *dbusReader) nextSerial() uint32 {
	d.serial++
	return d.serial
}

func (d *dbusReader) readMessage() (*dbusMessage, error) {
	fixed := make([]byte, 16)
	if _, err := io.ReadFull(d.reader, fixed); err != nil {
		return nil, err
	}
	bodyLen := int(binary.LittleEndian.Uint32(fixed[4:8]))
	serial := binary.LittleEndian.Uint32(fixed[8:12])
	fieldsLen := int(binary.LittleEndian.Uint32(fixed[12:16]))
	if fieldsLen < 0 || fieldsLen > 1<<20 || bodyLen < 0 || bodyLen > 1<<24 {
		return nil, fmt.Errorf("mensaje D-Bus inválido")
	}
	fields := make([]byte, fieldsLen)
	if _, err := io.ReadFull(d.reader, fields); err != nil {
		return nil, err
	}
	headerTotal := align(16+fieldsLen, 8)
	padding := headerTotal - (16 + fieldsLen)
	if padding > 0 {
		if _, err := io.ReadFull(d.reader, make([]byte, padding)); err != nil {
			return nil, err
		}
	}
	body := make([]byte, bodyLen)
	if _, err := io.ReadFull(d.reader, body); err != nil {
		return nil, err
	}
	msg := &dbusMessage{
		Type:   fixed[1],
		Flags:  fixed[2],
		Serial: serial,
		Body:   body,
	}
	offset := 0
	for offset < len(fields) {
		offset = align(offset, 8)
		if offset >= len(fields) {
			break
		}
		code := fields[offset]
		offset++
		if offset >= len(fields) {
			break
		}
		sigLen := int(fields[offset])
		offset++
		if offset+sigLen+1 > len(fields) {
			break
		}
		sig := string(fields[offset : offset+sigLen])
		offset += sigLen + 1
		switch sig {
		case "s", "o":
			value, next, ok := parseStringAt(fields, offset)
			if !ok {
				return msg, nil
			}
			offset = next
			switch code {
			case 1:
				msg.Path = value
			case 2:
				msg.Interface = value
			case 3:
				msg.Member = value
			case 6:
				msg.Destination = value
			case 7:
				msg.Sender = value
			}
		case "g":
			length := int(fields[offset])
			offset++
			if offset+length+1 > len(fields) {
				return msg, nil
			}
			if code == 8 {
				msg.Signature = string(fields[offset : offset+length])
			}
			offset += length + 1
		case "u":
			offset = align(offset, 4)
			if offset+4 > len(fields) {
				return msg, nil
			}
			value := binary.LittleEndian.Uint32(fields[offset : offset+4])
			offset += 4
			if code == 5 {
				msg.ReplySerial = value
			}
		default:
			// Campo desconocido: no hace falta para el servicio.
			return msg, nil
		}
	}
	return msg, nil
}

type fieldWriter struct {
	data []byte
}

func (f *fieldWriter) pad(alignment int) {
	for len(f.data)%alignment != 0 {
		f.data = append(f.data, 0)
	}
}

func (f *fieldWriter) writeString(code byte, sig, value string) {
	f.pad(8)
	f.data = append(f.data, code, byte(len(sig)))
	f.data = append(f.data, sig...)
	f.data = append(f.data, 0)
	f.pad(4)
	var length [4]byte
	binary.LittleEndian.PutUint32(length[:], uint32(len(value)))
	f.data = append(f.data, length[:]...)
	f.data = append(f.data, value...)
	f.data = append(f.data, 0)
}

func (f *fieldWriter) writeSignature(code byte, value string) {
	f.pad(8)
	f.data = append(f.data, code, 1, 'g', 0)
	f.data = append(f.data, byte(len(value)))
	f.data = append(f.data, value...)
	f.data = append(f.data, 0)
}

func (f *fieldWriter) writeUint32(code byte, value uint32) {
	f.pad(8)
	f.data = append(f.data, code, 1, 'u', 0)
	f.pad(4)
	var raw [4]byte
	binary.LittleEndian.PutUint32(raw[:], value)
	f.data = append(f.data, raw[:]...)
}

func buildMessage(msgType byte, serial uint32, fields *fieldWriter, body []byte) []byte {
	fieldsLen := len(fields.data)
	bodyOffset := align(16+fieldsLen, 8)
	padding := bodyOffset - 16 - fieldsLen
	out := make([]byte, 0, bodyOffset+len(body))
	header := make([]byte, 16)
	header[0] = 'l'
	header[1] = msgType
	header[2] = 0
	header[3] = 1
	binary.LittleEndian.PutUint32(header[4:8], uint32(len(body)))
	binary.LittleEndian.PutUint32(header[8:12], serial)
	binary.LittleEndian.PutUint32(header[12:16], uint32(fieldsLen))
	out = append(out, header...)
	out = append(out, fields.data...)
	out = append(out, make([]byte, padding)...)
	out = append(out, body...)
	return out
}

func marshalString(value string) []byte {
	out := make([]byte, 4, 5+len(value))
	binary.LittleEndian.PutUint32(out[0:4], uint32(len(value)))
	out = append(out, []byte(value)...)
	return append(out, 0)
}

func (d *dbusReader) send(payload []byte) error {
	_, err := d.conn.Write(payload)
	return err
}

func (d *dbusReader) callMethod(destination, path, interfaceName, member, signature string, body []byte) (uint32, error) {
	serial := d.nextSerial()
	fields := &fieldWriter{}
	fields.writeString(1, "o", path)
	fields.writeString(2, "s", interfaceName)
	fields.writeString(3, "s", member)
	fields.writeString(6, "s", destination)
	if signature != "" {
		fields.writeSignature(8, signature)
	}
	if err := d.send(buildMessage(typeMethodCall, serial, fields, body)); err != nil {
		return 0, err
	}
	return serial, nil
}

func (d *dbusReader) reply(call *dbusMessage, body []byte, signature string) error {
	fields := &fieldWriter{}
	fields.writeUint32(5, call.Serial)
	if call.Sender != "" {
		fields.writeString(6, "s", call.Sender)
	}
	if signature != "" {
		fields.writeSignature(8, signature)
	}
	return d.send(buildMessage(typeMethodReturn, d.nextSerial(), fields, body))
}

type encoder []byte

func (e *encoder) pad(alignment int) {
	for len(*e)%alignment != 0 {
		*e = append(*e, 0)
	}
}

func (e *encoder) string(value string) {
	*e = append(*e, marshalString(value)...)
}

func (e *encoder) uint32(value uint32) {
	e.pad(4)
	var raw [4]byte
	binary.LittleEndian.PutUint32(raw[:], value)
	*e = append(*e, raw[:]...)
}

func parseAddress() string {
	address := os.Getenv("DBUS_SESSION_BUS_ADDRESS")
	if address != "" {
		for _, entry := range strings.Split(address, ";") {
			if !strings.HasPrefix(entry, "unix:") {
				continue
			}
			params := strings.TrimPrefix(entry, "unix:")
			for _, pair := range strings.Split(params, ",") {
				key, value, found := strings.Cut(pair, "=")
				if !found {
					continue
				}
				decoded, err := url.PathUnescape(value)
				if err != nil {
					decoded = value
				}
				switch key {
				case "path":
					return "unix:" + decoded
				case "abstract":
					return "unix:@" + decoded
				}
			}
		}
	}
	if runtimeDir := os.Getenv("XDG_RUNTIME_DIR"); runtimeDir != "" {
		candidate := filepath.Join(runtimeDir, "bus")
		if _, err := os.Stat(candidate); err == nil {
			return "unix:" + candidate
		}
	}
	candidate := fmt.Sprintf("/run/user/%d/bus", os.Getuid())
	if _, err := os.Stat(candidate); err == nil {
		return "unix:" + candidate
	}
	return ""
}

func connectBus() (*dbusReader, error) {
	address := parseAddress()
	if address == "" {
		return nil, fmt.Errorf("sin DBUS_SESSION_BUS_ADDRESS")
	}
	network := "unix"
	target := strings.TrimPrefix(address, "unix:")
	if strings.HasPrefix(target, "@") {
		target = "\x00" + strings.TrimPrefix(target, "@")
	}
	conn, err := net.Dial(network, target)
	if err != nil {
		return nil, err
	}
	reader := bufio.NewReader(conn)
	uidHex := hex.EncodeToString([]byte(strconv.Itoa(os.Getuid())))
	if _, err := conn.Write([]byte("\x00AUTH EXTERNAL " + uidHex + "\r\n")); err != nil {
		return nil, err
	}
	if err := readAuth(reader); err != nil {
		conn.Close()
		return nil, err
	}
	if _, err := conn.Write([]byte("BEGIN\r\n")); err != nil {
		return nil, err
	}
	return &dbusReader{reader: reader, conn: conn, serial: 0}, nil
}

func readAuth(reader *bufio.Reader) error {
	for {
		line, err := reader.ReadString('\n')
		if err != nil {
			return err
		}
		line = strings.TrimSpace(line)
		if strings.HasPrefix(line, "OK ") || line == "OK" {
			return nil
		}
		if strings.HasPrefix(line, "REJECTED") {
			return fmt.Errorf("autenticación D-Bus rechazada: %s", line)
		}
	}
}

func serve(state *daemonState) error {
	dbus, err := connectBus()
	if err != nil {
		return err
	}
	defer dbus.conn.Close()
	helloSerial, err := dbus.callMethod("org.freedesktop.DBus", "/org/freedesktop/DBus",
		"org.freedesktop.DBus", "Hello", "", nil)
	if err != nil {
		return err
	}
	// Leer hasta la respuesta de Hello.
	for {
		msg, err := dbus.readMessage()
		if err != nil {
			return err
		}
		if msg.Type == typeMethodReturn && msg.ReplySerial == helloSerial {
			break
		}
	}
	body := &encoder{}
	body.string(busName)
	body.uint32(0)
	if _, err := dbus.callMethod("org.freedesktop.DBus", "/org/freedesktop/DBus",
		"org.freedesktop.DBus", "RequestName", "su", *body); err != nil {
		return err
	}
	fmt.Printf("%s listo.\n", busName)
	for {
		msg, err := dbus.readMessage()
		if err != nil {
			return err
		}
		if msg.Type != typeMethodCall {
			continue
		}
		switch msg.Member {
		case "PushState":
			raw, _, ok := parseStringAt(msg.Body, 0)
			if ok {
				state.pushState(raw)
			}
			if msg.Flags&flagNoReply == 0 {
				_ = dbus.reply(msg, nil, "")
			}
		case "GetState":
			if msg.Flags&flagNoReply == 0 {
				out := &encoder{}
				out.string(state.formatLines())
				_ = dbus.reply(msg, *out, "s")
			}
		case "Reload":
			state.load()
			if msg.Flags&flagNoReply == 0 {
				_ = dbus.reply(msg, nil, "")
			}
		default:
			if msg.Flags&flagNoReply == 0 {
				// Respuesta vacía para métodos auxiliares de introspección.
				_ = dbus.reply(msg, nil, "")
			}
		}
	}
}

func main() {
	state := newState()
	state.load()
	if err := serve(state); err != nil {
		fmt.Fprintf(os.Stderr, "ezku-desktops-daemon: %v\n", err)
		os.Exit(1)
	}
}
