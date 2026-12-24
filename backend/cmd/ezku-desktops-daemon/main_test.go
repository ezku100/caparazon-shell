package main

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"net"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func methodReturn(replySerial uint32, destination string, body []byte, signature string) []byte {
	fields := &fieldWriter{}
	fields.writeUint32(5, replySerial)
	if destination != "" {
		fields.writeString(6, "s", destination)
	}
	if signature != "" {
		fields.writeSignature(8, signature)
	}
	return buildMessage(typeMethodReturn, replySerial+1000, fields, body)
}

func methodCall(serial uint32, destination, member, sender string) []byte {
	fields := &fieldWriter{}
	fields.writeString(1, "o", objPath)
	fields.writeString(2, "s", iface)
	fields.writeString(3, "s", member)
	if destination != "" {
		fields.writeString(6, "s", destination)
	}
	if sender != "" {
		fields.writeString(7, "s", sender)
	}
	return buildMessage(typeMethodCall, serial, fields, nil)
}

func TestReadMessageParsesSenderAndDestination(t *testing.T) {
	raw := methodCall(5, busName, "GetState", ":1.42")
	reader := &dbusReader{reader: bufio.NewReader(bytes.NewReader(raw))}
	msg, err := reader.readMessage()
	if err != nil {
		t.Fatalf("readMessage: %v", err)
	}
	if msg.Destination != busName {
		t.Fatalf("Destination = %q, quiero %q", msg.Destination, busName)
	}
	if msg.Sender != ":1.42" {
		t.Fatalf("Sender = %q, quiero %q", msg.Sender, ":1.42")
	}
	if msg.Member != "GetState" {
		t.Fatalf("Member = %q", msg.Member)
	}
}

func TestReplyTargetsTheCallerSender(t *testing.T) {
	client, server := net.Pipe()
	defer client.Close()
	defer server.Close()

	call, err := (&dbusReader{reader: bufio.NewReader(bytes.NewReader(methodCall(7, busName, "GetState", ":1.42")))}).readMessage()
	if err != nil {
		t.Fatalf("readMessage: %v", err)
	}

	daemon := &dbusReader{reader: bufio.NewReader(server), conn: server}
	done := make(chan error, 1)
	go func() {
		body := &encoder{}
		body.string("current=1")
		done <- daemon.reply(call, *body, "s")
	}()

	replyReader := &dbusReader{reader: bufio.NewReader(client)}
	reply, err := replyReader.readMessage()
	if err != nil {
		t.Fatalf("leer respuesta: %v", err)
	}
	if err := <-done; err != nil {
		t.Fatalf("reply: %v", err)
	}
	if reply.Type != typeMethodReturn {
		t.Fatalf("tipo = %d, quiero method return", reply.Type)
	}
	if reply.ReplySerial != 7 {
		t.Fatalf("ReplySerial = %d, quiero 7", reply.ReplySerial)
	}
	if reply.Destination != ":1.42" {
		t.Fatalf("Destination = %q, quiero :1.42", reply.Destination)
	}
	if reply.Signature != "s" {
		t.Fatalf("Signature = %q, quiero s", reply.Signature)
	}
	// body: uint32 length + texto + NUL
	if len(reply.Body) < 4 {
		t.Fatalf("cuerpo vacío: %q", reply.Body)
	}
	length := int(binary.LittleEndian.Uint32(reply.Body[:4]))
	text := string(reply.Body[4 : 4+length])
	if text != "current=1" {
		t.Fatalf("cuerpo = %q", text)
	}
}

// fakeBus implementa lo mínimo del bus de sesión para probar serve() de punta
// a punta: auth, Hello, RequestName y luego una llamada GetState desde :1.42.
func fakeBus(t *testing.T, conn net.Conn) (map[string]any, error) {
	t.Helper()
	reader := bufio.NewReader(conn)
	writer := &dbusReader{reader: reader, conn: conn}

	authLine, err := reader.ReadString('\n')
	if err != nil {
		return nil, err
	}
	if !strings.HasPrefix(authLine, "\x00AUTH EXTERNAL ") {
		return nil, &net.AddrError{Err: "auth inesperada: " + strings.TrimSpace(authLine), Addr: "dbus"}
	}
	if _, err := conn.Write([]byte("OK 0123456789abcdef\r\n")); err != nil {
		return nil, err
	}
	begin, err := reader.ReadString('\n')
	if err != nil {
		return nil, err
	}
	if strings.TrimSpace(begin) != "BEGIN" {
		return nil, &net.AddrError{Err: "se esperaba BEGIN", Addr: "dbus"}
	}

	hello, err := writer.readMessage()
	if err != nil {
		return nil, err
	}
	if hello.Member != "Hello" {
		return nil, &net.AddrError{Err: "se esperaba Hello", Addr: "dbus"}
	}
	if err := writer.send(methodReturn(hello.Serial, ":1.0", marshalString(":1.0"), "s")); err != nil {
		return nil, err
	}

	requestName, err := writer.readMessage()
	if err != nil {
		return nil, err
	}
	if requestName.Member != "RequestName" {
		return nil, &net.AddrError{Err: "se esperaba RequestName", Addr: "dbus"}
	}
	if err := writer.send(methodReturn(requestName.Serial, ":1.0", []byte{1, 0, 0, 0}, "u")); err != nil {
		return nil, err
	}

	if err := writer.send(methodCall(77, busName, "GetState", ":1.42")); err != nil {
		return nil, err
	}
	reply, err := writer.readMessage()
	if err != nil {
		return nil, err
	}
	length := 0
	text := ""
	if len(reply.Body) >= 4 {
		length = int(binary.LittleEndian.Uint32(reply.Body[:4]))
		if 4+length <= len(reply.Body) {
			text = string(reply.Body[4 : 4+length])
		}
	}
	return map[string]any{
		"type":        int(reply.Type),
		"replySerial": int(reply.ReplySerial),
		"destination": reply.Destination,
		"signature":   reply.Signature,
		"body":        text,
	}, nil
}

func TestServeRepliesGetStateToCallerSender(t *testing.T) {
	dir, err := os.MkdirTemp("/tmp", "ezkudbus-")
	if err != nil {
		t.Fatalf("tempdir: %v", err)
	}
	defer os.RemoveAll(dir)
	socket := filepath.Join(dir, "bus")
	listener, err := net.Listen("unix", socket)
	if err != nil {
		t.Fatalf("listen: %v", err)
	}
	defer listener.Close()
	t.Setenv("DBUS_SESSION_BUS_ADDRESS", "unix:path="+socket)
	t.Setenv("HOME", t.TempDir())

	state := newState()
	state.Current = 2
	state.Desktops = []map[string]any{{"pos": float64(1), "id": "uno", "name": "Uno"}}

	serveDone := make(chan error, 1)
	go func() { serveDone <- serve(state) }()

	conn, err := listener.Accept()
	if err != nil {
		t.Fatalf("accept: %v", err)
	}
	response, busErr := fakeBus(t, conn)
	_ = conn.Close()

	if busErr != nil {
		t.Fatalf("fake bus: %v", busErr)
	}
	if response["type"] != int(typeMethodReturn) {
		t.Fatalf("tipo de respuesta = %v", response["type"])
	}
	if response["replySerial"] != 77 {
		t.Fatalf("reply_serial = %v, quiero 77", response["replySerial"])
	}
	if response["destination"] != ":1.42" {
		t.Fatalf("destination = %v, quiero :1.42", response["destination"])
	}
	if response["signature"] != "s" {
		t.Fatalf("signature = %v, quiero s", response["signature"])
	}
	body, _ := response["body"].(string)
	if !strings.Contains(body, "current=2") || !strings.Contains(body, "1\tuno\tUno\t0") {
		t.Fatalf("cuerpo inesperado: %q", body)
	}

	select {
	case <-serveDone:
	case <-time.After(3 * time.Second):
		t.Fatal("serve no terminó al cerrar la conexión")
	}
}

func TestSaveWritesAtomicallyWithReadableMode(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	state := newState()
	state.Current = 3
	state.save()

	path := filepath.Join(home, ".cache", "ezku-desktops.json")
	info, err := os.Stat(path)
	if err != nil {
		t.Fatalf("stat: %v", err)
	}
	if info.Mode().Perm() != 0o644 {
		t.Fatalf("permisos = %o, quiero 644", info.Mode().Perm())
	}
	entries, err := os.ReadDir(filepath.Dir(path))
	if err != nil {
		t.Fatalf("readdir: %v", err)
	}
	for _, entry := range entries {
		if entry.Name() != filepath.Base(path) {
			t.Fatalf("sobró temporal: %s", entry.Name())
		}
	}
}
