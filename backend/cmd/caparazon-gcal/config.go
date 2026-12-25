package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
	"unicode"
)

var palette = []string{
	"#4285F4",
	"#EA4335",
	"#FBBC05",
	"#34A853",
	"#A142F4",
	"#24C1E0",
	"#FF6D01",
	"#E91E63",
}

type CalendarError struct {
	Message string
}

func (err *CalendarError) Error() string {
	return err.Message
}

func calendarError(message string) *CalendarError {
	return &CalendarError{Message: message}
}

// Calendar es un calendario vinculado por su URL secreta de iCal.
type Calendar struct {
	ID      string
	Name    string
	Color   string
	Enabled bool
	ICalURL string
}

type calendarPublic struct {
	ID       string `json:"id"`
	Name     string `json:"name"`
	Color    string `json:"color"`
	Enabled  bool   `json:"enabled"`
	ICalTail string `json:"ical_tail"`
}

type configEntry struct {
	ID      string `json:"id"`
	Name    string `json:"name"`
	Color   string `json:"color"`
	Enabled bool   `json:"enabled"`
	ICalURL string `json:"ical_url"`
}

type configPayload struct {
	Calendars []configEntry `json:"calendars"`
}

func homeDir() string {
	if home := os.Getenv("HOME"); home != "" {
		return home
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "."
	}
	return home
}

func configHome() string {
	if xdg := strings.TrimSpace(os.Getenv("XDG_CONFIG_HOME")); xdg != "" {
		return xdg
	}
	return filepath.Join(homeDir(), ".config")
}

func cacheHome() string {
	if xdg := strings.TrimSpace(os.Getenv("XDG_CACHE_HOME")); xdg != "" {
		return xdg
	}
	return filepath.Join(homeDir(), ".cache")
}

func configPath() string {
	return filepath.Join(configHome(), "caparazon", "calendar.json")
}

func cacheDir() string {
	return filepath.Join(cacheHome(), "caparazon", "calendar")
}

func writeFileAtomic(path string, data []byte, mode os.FileMode) error {
	parent := filepath.Dir(path)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(parent, "."+filepath.Base(path)+".*.tmp")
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

var nonSlugRe = regexp.MustCompile(`[^a-z0-9]+`)

var asciiFold = map[rune]rune{
	'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a',
	'Á': 'a', 'À': 'a', 'Ä': 'a', 'Â': 'a', 'Ã': 'a', 'Å': 'a', 'Ā': 'a', 'Ă': 'a', 'Ą': 'a',
	'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'ē': 'e', 'ĕ': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e',
	'É': 'e', 'È': 'e', 'Ë': 'e', 'Ê': 'e', 'Ē': 'e', 'Ĕ': 'e', 'Ė': 'e', 'Ę': 'e', 'Ě': 'e',
	'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ĩ': 'i', 'ī': 'i', 'ĭ': 'i', 'į': 'i', 'ı': 'i',
	'Í': 'i', 'Ì': 'i', 'Ï': 'i', 'Î': 'i', 'Ĩ': 'i', 'Ī': 'i', 'Ĭ': 'i', 'Į': 'i', 'İ': 'i',
	'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', 'ō': 'o', 'ŏ': 'o', 'ő': 'o',
	'Ó': 'o', 'Ò': 'o', 'Ö': 'o', 'Ô': 'o', 'Õ': 'o', 'Ø': 'o', 'Ō': 'o', 'Ŏ': 'o', 'Ő': 'o',
	'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ũ': 'u', 'ū': 'u', 'ŭ': 'u', 'ů': 'u', 'ű': 'u', 'ų': 'u',
	'Ú': 'u', 'Ù': 'u', 'Ü': 'u', 'Û': 'u', 'Ũ': 'u', 'Ū': 'u', 'Ŭ': 'u', 'Ů': 'u', 'Ű': 'u', 'Ų': 'u',
	'ñ': 'n', 'ń': 'n', 'ň': 'n',
	'Ñ': 'n', 'Ń': 'n', 'Ň': 'n',
	'ç': 'c', 'ć': 'c', 'ĉ': 'c', 'ċ': 'c', 'č': 'c',
	'Ç': 'c', 'Ć': 'c', 'Ĉ': 'c', 'Ċ': 'c', 'Č': 'c',
	'ý': 'y', 'ÿ': 'y', 'ŷ': 'y', 'Ý': 'y', 'Ÿ': 'y', 'Ŷ': 'y',
	'ž': 'z', 'ź': 'z', 'ż': 'z', 'Ž': 'z', 'Ź': 'z', 'Ż': 'z',
	'š': 's', 'ś': 's', 'ş': 's', 'Š': 's', 'Ś': 's', 'Ş': 's',
	'ğ': 'g', 'Ğ': 'g', 'ř': 'r', 'Ř': 'r', 'ť': 't', 'Ť': 't',
	'ď': 'd', 'Ď': 'd', 'ľ': 'l', 'Ľ': 'l', 'ł': 'l', 'Ł': 'l',
	'ð': 'd', 'Ð': 'd', 'þ': 't', 'Þ': 't',
	'ß': 's',
}

func slugify(name string) string {
	var folded strings.Builder
	for _, r := range name {
		if r < 128 {
			folded.WriteRune(unicode.ToLower(r))
			continue
		}
		if mapped, ok := asciiFold[r]; ok {
			folded.WriteRune(mapped)
		}
	}
	slug := nonSlugRe.ReplaceAllString(folded.String(), "-")
	slug = strings.Trim(slug, "-")
	if slug == "" {
		return "calendario"
	}
	return slug
}

func uniqueID(name string, existing []Calendar) string {
	base := slugify(name)
	taken := make(map[string]bool, len(existing))
	for _, calendar := range existing {
		taken[calendar.ID] = true
	}
	if !taken[base] {
		return base
	}
	suffix := 2
	for taken[fmt.Sprintf("%s-%d", base, suffix)] {
		suffix++
	}
	return fmt.Sprintf("%s-%d", base, suffix)
}

var genericSegments = map[string]bool{
	"basic": true, "cal": true, "calendar": true, "feed": true,
	"ical": true, "ics": true, "owa": true, "private": true, "public": true,
}

func icalTail(rawURL string) string {
	parsed, err := url.Parse(rawURL)
	path := ""
	if err == nil {
		path = parsed.EscapedPath()
		if path == "" {
			path = parsed.Path
		}
	}
	if path == "" {
		path = rawURL
	}
	segments := make([]string, 0)
	for _, segment := range strings.Split(path, "/") {
		if segment == "" {
			continue
		}
		limpio, err := url.PathUnescape(segment)
		if err != nil {
			limpio = segment
		}
		if strings.HasSuffix(strings.ToLower(limpio), ".ics") {
			limpio = limpio[:len(limpio)-4]
		}
		if genericSegments[strings.ToLower(limpio)] {
			continue
		}
		segments = append(segments, limpio)
	}
	if len(segments) == 0 {
		return ""
	}
	candidate := segments[len(segments)-1]
	if strings.HasPrefix(strings.ToLower(candidate), "private-") {
		if _, rest, found := strings.Cut(candidate, "-"); found {
			candidate = rest
		}
	}
	if index := strings.Index(candidate, "@"); index >= 0 {
		candidate = candidate[:index]
	}
	runes := []rune(candidate)
	if len(runes) > 4 {
		runes = runes[len(runes)-4:]
	}
	return string(runes)
}

func calendarToJSON(calendar Calendar) calendarPublic {
	return calendarPublic{
		ID:       calendar.ID,
		Name:     calendar.Name,
		Color:    calendar.Color,
		Enabled:  calendar.Enabled,
		ICalTail: icalTail(calendar.ICalURL),
	}
}

func decodeAny(data []byte) (interface{}, error) {
	decoder := json.NewDecoder(bytes.NewReader(data))
	var value interface{}
	if err := decoder.Decode(&value); err != nil {
		return nil, err
	}
	var extra interface{}
	if err := decoder.Decode(&extra); !errors.Is(err, io.EOF) {
		if err == nil {
			return nil, errors.New("json con datos extra")
		}
		return nil, err
	}
	return value, nil
}

func encodeAny(payload interface{}) ([]byte, error) {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	if err := encoder.Encode(payload); err != nil {
		return nil, err
	}
	return bytes.TrimSuffix(buffer.Bytes(), []byte("\n")), nil
}

func encodeIndented(payload interface{}) ([]byte, error) {
	var buffer bytes.Buffer
	encoder := json.NewEncoder(&buffer)
	encoder.SetEscapeHTML(false)
	encoder.SetIndent("", "  ")
	if err := encoder.Encode(payload); err != nil {
		return nil, err
	}
	return bytes.TrimSuffix(buffer.Bytes(), []byte("\n")), nil
}

func calendarFromEntry(entry map[string]interface{}) (Calendar, bool) {
	identifier, okID := entry["id"].(string)
	name, okName := entry["name"].(string)
	rawURL, okURL := entry["ical_url"].(string)
	if !okID || !okName || !okURL || rawURL == "" {
		return Calendar{}, false
	}
	color := "#4285F4"
	if value, ok := entry["color"].(string); ok && value != "" {
		color = value
	}
	enabled := true
	if value, ok := entry["enabled"].(bool); ok {
		enabled = value
	}
	return Calendar{
		ID:      identifier,
		Name:    name,
		Color:   color,
		Enabled: enabled,
		ICalURL: rawURL,
	}, true
}

func loadConfig(path string) []Calendar {
	if path == "" {
		path = configPath()
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return []Calendar{}
	}
	decoded, err := decodeAny(data)
	if err != nil {
		return []Calendar{}
	}
	obj, ok := decoded.(map[string]interface{})
	if !ok {
		return []Calendar{}
	}
	entries, ok := obj["calendars"].([]interface{})
	if !ok {
		return []Calendar{}
	}
	calendars := make([]Calendar, 0, len(entries))
	for _, item := range entries {
		entry, ok := item.(map[string]interface{})
		if !ok {
			continue
		}
		if calendar, ok := calendarFromEntry(entry); ok {
			calendars = append(calendars, calendar)
		}
	}
	return calendars
}

func saveConfig(calendars []Calendar, path string) error {
	if path == "" {
		path = configPath()
	}
	parent := filepath.Dir(path)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return err
	}
	_ = os.Chmod(parent, 0o700)
	entries := make([]configEntry, 0, len(calendars))
	for _, calendar := range calendars {
		entries = append(entries, configEntry{
			ID:      calendar.ID,
			Name:    calendar.Name,
			Color:   calendar.Color,
			Enabled: calendar.Enabled,
			ICalURL: calendar.ICalURL,
		})
	}
	encoded, err := encodeIndented(configPayload{Calendars: entries})
	if err != nil {
		return err
	}
	if err := writeFileAtomic(path, encoded, 0o600); err != nil {
		return err
	}
	_ = os.Chmod(path, 0o600)
	return nil
}

func decodeCharset(body []byte, charset string) string {
	charset = strings.ToLower(strings.TrimSpace(charset))
	switch charset {
	case "iso-8859-1", "latin1", "latin-1", "windows-1252":
		runes := make([]rune, len(body))
		for index, value := range body {
			runes[index] = rune(value)
		}
		return string(runes)
	case "", "utf-8", "utf8":
		return strings.ToValidUTF8(string(body), "\uFFFD")
	default:
		return strings.ToValidUTF8(string(body), "\uFFFD")
	}
}

func fetchICS(rawURL string) (string, error) {
	parsed, err := url.Parse(rawURL)
	if err != nil || (parsed.Scheme != "http" && parsed.Scheme != "https") {
		return "", calendarError("la dirección debe empezar por http:// o https://")
	}
	request, err := http.NewRequest(http.MethodGet, rawURL, nil)
	if err != nil {
		return "", calendarError("no se pudo descargar el calendario")
	}
	request.Header.Set("User-Agent", "Caparazón/1.0")
	client := &http.Client{Timeout: 10 * time.Second}
	response, err := client.Do(request)
	if err != nil {
		return "", calendarError("no se pudo descargar el calendario")
	}
	defer response.Body.Close()
	if response.StatusCode >= 400 {
		_, _ = io.Copy(io.Discard, response.Body)
		return "", calendarError("no se pudo descargar el calendario")
	}
	body, err := io.ReadAll(response.Body)
	if err != nil {
		return "", calendarError("no se pudo descargar el calendario")
	}
	charset := "utf-8"
	if mediaType, params, err := mime.ParseMediaType(response.Header.Get("Content-Type")); err == nil && mediaType != "" {
		if value, ok := params["charset"]; ok && value != "" {
			charset = value
		}
	}
	return decodeCharset(body, charset), nil
}

func validateURL(rawURL string) (string, error) {
	text, err := fetchICS(rawURL)
	if err != nil {
		return "", err
	}
	if !strings.Contains(text, "BEGIN:VCALENDAR") {
		return "", calendarError("la dirección no responde con un calendario iCal")
	}
	return text, nil
}

func readCachedICS(calendarID string, maxAge int64, cachePath string) (string, bool) {
	directory := cachePath
	if directory == "" {
		directory = cacheDir()
	}
	file := filepath.Join(directory, calendarID+".ics")
	info, err := os.Stat(file)
	if err != nil {
		return "", false
	}
	age := time.Since(info.ModTime()).Seconds()
	if age > float64(maxAge) {
		return "", false
	}
	data, err := os.ReadFile(file)
	if err != nil {
		return "", false
	}
	return string(data), true
}

func writeCachedICS(calendarID, text, cachePath string) {
	directory := cachePath
	if directory == "" {
		directory = cacheDir()
	}
	if err := os.MkdirAll(directory, 0o755); err != nil {
		return
	}
	_ = os.Chmod(directory, 0o700)
	file := filepath.Join(directory, calendarID+".ics")
	_ = writeFileAtomic(file, []byte(text), 0o644)
}

func calendarNameFromICS(text, fallback string) string {
	for _, line := range unfoldICS(text) {
		prop := splitProperty(line)
		if prop != nil && prop.Name == "X-WR-CALNAME" && prop.Value != "" {
			return prop.Value
		}
	}
	return fallback
}

func freeColor(calendars []Calendar) string {
	used := make(map[string]bool)
	for _, calendar := range calendars {
		used[strings.ToUpper(calendar.Color)] = true
	}
	for _, color := range palette {
		if !used[strings.ToUpper(color)] {
			return color
		}
	}
	return palette[0]
}

func findCalendar(calendars []Calendar, identifier string) (Calendar, error) {
	for _, calendar := range calendars {
		if calendar.ID == identifier {
			return calendar, nil
		}
	}
	return Calendar{}, calendarError(fmt.Sprintf("no existe el calendario '%s'", identifier))
}

func parseISODate(value string) (time.Time, error) {
	stamp, err := time.Parse("2006-01-02", value)
	if err != nil {
		return time.Time{}, calendarError("las fechas deben tener el formato AAAA-MM-DD")
	}
	return civilDate(stamp.Year(), stamp.Month(), stamp.Day()), nil
}

var colorRe = regexp.MustCompile(`^#[0-9A-Fa-f]{6}$`)

func parseColor(value string) (string, error) {
	if !colorRe.MatchString(value) {
		return "", calendarError("el color debe tener el formato #rrggbb")
	}
	return strings.ToUpper(value), nil
}

func parseBool(value string) (bool, error) {
	switch strings.ToLower(value) {
	case "true", "1", "si", "sí":
		return true, nil
	case "false", "0", "no":
		return false, nil
	}
	return false, calendarError("el valor debe ser true o false")
}

type eventJSON struct {
	ID           string `json:"id"`
	CalendarID   string `json:"calendar_id"`
	CalendarName string `json:"calendar_name"`
	Color        string `json:"color"`
	Name         string `json:"name"`
	AllDay       bool   `json:"all_day"`
	Start        string `json:"start"`
	End          string `json:"end"`
}

type payloadError struct {
	ID      string `json:"id"`
	Name    string `json:"name"`
	Message string `json:"message"`
}

type eventsPayload struct {
	OK        bool                   `json:"ok"`
	Calendars []calendarPublic       `json:"calendars"`
	ByDay     map[string][]eventJSON `json:"by_day"`
	Stale     bool                   `json:"stale"`
	Errors    []payloadError         `json:"errors"`
}

func formatISO(stamp time.Time) string {
	return stamp.Format("2006-01-02T15:04:05-07:00")
}

func eventToJSON(event Event, calendar Calendar) eventJSON {
	start := event.Start.Format("2006-01-02")
	end := event.End.Format("2006-01-02")
	if !event.AllDay {
		start = formatISO(event.Start)
		end = formatISO(event.End)
	}
	return eventJSON{
		ID:           calendar.ID + ":" + event.UID,
		CalendarID:   calendar.ID,
		CalendarName: calendar.Name,
		Color:        calendar.Color,
		Name:         event.Summary,
		AllDay:       event.AllDay,
		Start:        start,
		End:          end,
	}
}

func buildPayload(calendars []Calendar, dateFrom, dateTo time.Time,
	fetcher func(string) (string, error), cacheMaxAge int64, cachePath string) eventsPayload {
	byDay := make(map[string][]eventJSON)
	errorsList := make([]payloadError, 0)
	stale := false
	publicCalendars := make([]calendarPublic, 0, len(calendars))
	for _, calendar := range calendars {
		publicCalendars = append(publicCalendars, calendarToJSON(calendar))
	}
	for _, calendar := range calendars {
		if !calendar.Enabled {
			continue
		}
		text, ok := readCachedICS(calendar.ID, cacheMaxAge, cachePath)
		if !ok {
			fetched, err := fetcher(calendar.ICalURL)
			if err != nil {
				errorsList = append(errorsList, payloadError{
					ID:      calendar.ID,
					Name:    calendar.Name,
					Message: err.Error(),
				})
				cached, hasCached := readCachedICS(calendar.ID, 1_000_000_000, cachePath)
				if !hasCached {
					continue
				}
				text = cached
				stale = true
			} else {
				text = fetched
				writeCachedICS(calendar.ID, text, cachePath)
			}
		}
		events, err := parseICS(text)
		if err != nil {
			errorsList = append(errorsList, payloadError{
				ID:      calendar.ID,
				Name:    calendar.Name,
				Message: err.Error(),
			})
			continue
		}
		expanded := expandEvents(events, dateFrom, dateTo)
		for day, dayEvents := range groupByDay(expanded) {
			for _, event := range dayEvents {
				byDay[day] = append(byDay[day], eventToJSON(event, calendar))
			}
		}
	}
	for day, dayEvents := range byDay {
		sort.SliceStable(dayEvents, func(i, j int) bool {
			return dayEvents[i].Start < dayEvents[j].Start
		})
		byDay[day] = dayEvents
	}
	return eventsPayload{
		OK:        len(errorsList) == 0,
		Calendars: publicCalendars,
		ByDay:     byDay,
		Stale:     stale,
		Errors:    errorsList,
	}
}
