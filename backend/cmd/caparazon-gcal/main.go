// Calendarios iCal (Google Calendar) para Caparazón Shell.
//
// Es el único dueño de la credencial: guarda las URL secretas con permisos
// 600, descarga el ICS con caché y publica un JSON normalizado que consume
// CalendarService.qml. Interpreta el ICS, expande recurrencias y agrupa por
// día.
package main

import (
	"fmt"
	"os"
	"strings"
	_ "time/tzdata"
)

type Options struct {
	Config   string
	CacheDir string
}

func printJSON(payload interface{}) {
	encoded, err := encodeAny(payload)
	if err != nil {
		os.Exit(1)
	}
	fmt.Println(string(encoded))
}

func fail(err error) {
	message := err.Error()
	printJSON(struct {
		OK    bool   `json:"ok"`
		Error string `json:"error"`
	}{OK: false, Error: message})
	os.Exit(1)
}

func commandCalendars(options Options) (interface{}, error) {
	calendars := loadConfig(options.Config)
	public := make([]calendarPublic, 0, len(calendars))
	for _, calendar := range calendars {
		public = append(public, calendarToJSON(calendar))
	}
	return struct {
		OK        bool             `json:"ok"`
		Calendars []calendarPublic `json:"calendars"`
	}{OK: true, Calendars: public}, nil
}

func commandEvents(options Options, rest []string) (interface{}, error) {
	dateFromText := ""
	dateToText := ""
	hasFrom := false
	hasTo := false
	for index := 0; index < len(rest); index++ {
		arg := rest[index]
		switch {
		case arg == "--from":
			if index+1 >= len(rest) {
				os.Exit(2)
			}
			index++
			dateFromText = rest[index]
			hasFrom = true
		case strings.HasPrefix(arg, "--from="):
			dateFromText = strings.TrimPrefix(arg, "--from=")
			hasFrom = true
		case arg == "--to":
			if index+1 >= len(rest) {
				os.Exit(2)
			}
			index++
			dateToText = rest[index]
			hasTo = true
		case strings.HasPrefix(arg, "--to="):
			dateToText = strings.TrimPrefix(arg, "--to=")
			hasTo = true
		default:
			os.Exit(2)
		}
	}
	if !hasFrom || !hasTo {
		os.Exit(2)
	}
	calendars := loadConfig(options.Config)
	dateFrom, err := parseISODate(dateFromText)
	if err != nil {
		return nil, err
	}
	dateTo, err := parseISODate(dateToText)
	if err != nil {
		return nil, err
	}
	return buildPayload(calendars, dateFrom, dateTo, fetchICS, 900, options.CacheDir), nil
}

func commandSetURL(options Options, rest []string) (interface{}, error) {
	rawURL := ""
	name := ""
	color := ""
	for index := 0; index < len(rest); index++ {
		arg := rest[index]
		switch {
		case arg == "--name":
			if index+1 >= len(rest) {
				os.Exit(2)
			}
			index++
			name = rest[index]
		case strings.HasPrefix(arg, "--name="):
			name = strings.TrimPrefix(arg, "--name=")
		case arg == "--color":
			if index+1 >= len(rest) {
				os.Exit(2)
			}
			index++
			color = rest[index]
		case strings.HasPrefix(arg, "--color="):
			color = strings.TrimPrefix(arg, "--color=")
		default:
			if rawURL != "" {
				os.Exit(2)
			}
			rawURL = arg
		}
	}
	if rawURL == "" {
		os.Exit(2)
	}
	calendars := loadConfig(options.Config)
	text, err := validateURL(rawURL)
	if err != nil {
		return nil, err
	}
	if name == "" {
		name = calendarNameFromICS(text, "Calendario")
	}
	chosenColor := ""
	if color != "" {
		parsed, err := parseColor(color)
		if err != nil {
			return nil, err
		}
		chosenColor = parsed
	} else {
		chosenColor = freeColor(calendars)
	}
	identifier := uniqueID(name, calendars)
	calendars = append(calendars, Calendar{
		ID:      identifier,
		Name:    name,
		Color:   chosenColor,
		Enabled: true,
		ICalURL: rawURL,
	})
	if err := saveConfig(calendars, options.Config); err != nil {
		return nil, err
	}
	return struct {
		OK    bool   `json:"ok"`
		ID    string `json:"id"`
		Name  string `json:"name"`
		Color string `json:"color"`
	}{OK: true, ID: identifier, Name: name, Color: chosenColor}, nil
}

func commandRemove(options Options, rest []string) (interface{}, error) {
	if len(rest) < 1 {
		os.Exit(2)
	}
	identifier := rest[0]
	calendars := loadConfig(options.Config)
	remaining := make([]Calendar, 0, len(calendars))
	for _, calendar := range calendars {
		if calendar.ID != identifier {
			remaining = append(remaining, calendar)
		}
	}
	if len(remaining) == len(calendars) {
		return nil, calendarError("no existe el calendario '" + identifier + "'")
	}
	if err := saveConfig(remaining, options.Config); err != nil {
		return nil, err
	}
	return struct {
		OK bool   `json:"ok"`
		ID string `json:"id"`
	}{OK: true, ID: identifier}, nil
}

func replaceCalendar(calendars []Calendar, identifier string, update func(Calendar) Calendar) ([]Calendar, error) {
	if _, err := findCalendar(calendars, identifier); err != nil {
		return nil, err
	}
	updated := make([]Calendar, 0, len(calendars))
	for _, calendar := range calendars {
		if calendar.ID == identifier {
			calendar = update(calendar)
		}
		updated = append(updated, calendar)
	}
	return updated, nil
}

func commandSetEnabled(options Options, rest []string) (interface{}, error) {
	if len(rest) < 2 {
		os.Exit(2)
	}
	identifier, value := rest[0], rest[1]
	calendars := loadConfig(options.Config)
	enabled, err := parseBool(value)
	if err != nil {
		return nil, err
	}
	updated, err := replaceCalendar(calendars, identifier, func(calendar Calendar) Calendar {
		calendar.Enabled = enabled
		return calendar
	})
	if err != nil {
		return nil, err
	}
	if err := saveConfig(updated, options.Config); err != nil {
		return nil, err
	}
	return struct {
		OK      bool   `json:"ok"`
		ID      string `json:"id"`
		Enabled bool   `json:"enabled"`
	}{OK: true, ID: identifier, Enabled: enabled}, nil
}

func commandSetName(options Options, rest []string) (interface{}, error) {
	if len(rest) < 2 {
		os.Exit(2)
	}
	identifier, name := rest[0], rest[1]
	calendars := loadConfig(options.Config)
	updated, err := replaceCalendar(calendars, identifier, func(calendar Calendar) Calendar {
		calendar.Name = name
		return calendar
	})
	if err != nil {
		return nil, err
	}
	if err := saveConfig(updated, options.Config); err != nil {
		return nil, err
	}
	return struct {
		OK   bool   `json:"ok"`
		ID   string `json:"id"`
		Name string `json:"name"`
	}{OK: true, ID: identifier, Name: name}, nil
}

func commandSetColor(options Options, rest []string) (interface{}, error) {
	if len(rest) < 2 {
		os.Exit(2)
	}
	identifier, color := rest[0], rest[1]
	calendars := loadConfig(options.Config)
	parsed, err := parseColor(color)
	if err != nil {
		return nil, err
	}
	updated, err := replaceCalendar(calendars, identifier, func(calendar Calendar) Calendar {
		calendar.Color = parsed
		return calendar
	})
	if err != nil {
		return nil, err
	}
	if err := saveConfig(updated, options.Config); err != nil {
		return nil, err
	}
	return struct {
		OK    bool   `json:"ok"`
		ID    string `json:"id"`
		Color string `json:"color"`
	}{OK: true, ID: identifier, Color: parsed}, nil
}

func main() {
	args := os.Args[1:]
	options := Options{}
	index := 0
	for index < len(args) {
		arg := args[index]
		switch {
		case arg == "--config":
			if index+1 >= len(args) {
				os.Exit(2)
			}
			options.Config = args[index+1]
			index += 2
		case strings.HasPrefix(arg, "--config="):
			options.Config = strings.TrimPrefix(arg, "--config=")
			index++
		case arg == "--cache-dir":
			if index+1 >= len(args) {
				os.Exit(2)
			}
			options.CacheDir = args[index+1]
			index += 2
		case strings.HasPrefix(arg, "--cache-dir="):
			options.CacheDir = strings.TrimPrefix(arg, "--cache-dir=")
			index++
		default:
			goto parsed
		}
	}
parsed:
	if index >= len(args) {
		os.Exit(2)
	}
	command := args[index]
	rest := args[index+1:]
	var payload interface{}
	var err error
	switch command {
	case "calendars":
		payload, err = commandCalendars(options)
	case "events":
		payload, err = commandEvents(options, rest)
	case "set-url":
		payload, err = commandSetURL(options, rest)
	case "remove":
		payload, err = commandRemove(options, rest)
	case "set-enabled":
		payload, err = commandSetEnabled(options, rest)
	case "set-name":
		payload, err = commandSetName(options, rest)
	case "set-color":
		payload, err = commandSetColor(options, rest)
	default:
		os.Exit(2)
	}
	if err != nil {
		fail(err)
	}
	printJSON(payload)
}
