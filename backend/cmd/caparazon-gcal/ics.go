package main

import (
	"fmt"
	"sort"
	"strconv"
	"strings"
	"time"
)

// Event es un evento de calendario en su zona horaria original.
type Event struct {
	UID     string
	Summary string
	Start   time.Time
	End     time.Time
	AllDay  bool
	RRule   string
	Exdates []time.Time
}

type icsProperty struct {
	Name   string
	Params map[string]string
	Value  string
}

func localZone() *time.Location {
	if time.Local != nil {
		return time.Local
	}
	return time.UTC
}

func zoneFor(name string, fallback *time.Location) *time.Location {
	if name == "" {
		return fallback
	}
	location, err := time.LoadLocation(name)
	if err != nil {
		return fallback
	}
	return location
}

func unfoldICS(text string) []string {
	normalized := strings.ReplaceAll(text, "\r\n", "\n")
	normalized = strings.ReplaceAll(normalized, "\r", "\n")
	lines := make([]string, 0)
	for _, line := range strings.Split(normalized, "\n") {
		if len(line) > 0 && (line[0] == ' ' || line[0] == '\t') && len(lines) > 0 {
			lines[len(lines)-1] += line[1:]
		} else {
			lines = append(lines, line)
		}
	}
	return lines
}

func splitProperty(line string) *icsProperty {
	index := strings.Index(line, ":")
	if index < 0 {
		return nil
	}
	head := line[:index]
	value := strings.TrimSpace(line[index+1:])
	parts := strings.Split(head, ";")
	name := strings.ToUpper(strings.TrimSpace(parts[0]))
	if name == "" {
		return nil
	}
	params := make(map[string]string)
	for _, part := range parts[1:] {
		key, raw, found := strings.Cut(part, "=")
		if !found {
			raw = ""
		}
		params[strings.ToUpper(strings.TrimSpace(key))] = strings.Trim(strings.TrimSpace(raw), "\"")
	}
	return &icsProperty{Name: name, Params: params, Value: value}
}

func parseICSTime(value string, zone *time.Location) (time.Time, error) {
	text := strings.TrimSpace(value)
	if strings.HasSuffix(text, "Z") {
		return time.ParseInLocation("20060102T150405", strings.TrimSuffix(text, "Z"), time.UTC)
	}
	if strings.Contains(text, "T") {
		return time.ParseInLocation("20060102T150405", text, zone)
	}
	return time.ParseInLocation("20060102", text, zone)
}

func firstProperty(props map[string][]*icsProperty, name string) *icsProperty {
	found := props[name]
	if len(found) == 0 {
		return nil
	}
	return found[0]
}

func buildEvent(props map[string][]*icsProperty, calendarZone *time.Location, index int) (Event, error) {
	startProp := firstProperty(props, "DTSTART")
	if startProp == nil {
		return Event{}, fmt.Errorf("evento sin DTSTART")
	}
	zone := zoneFor(startProp.Params["TZID"], calendarZone)
	allDay := strings.ToUpper(startProp.Params["VALUE"]) == "DATE"
	start, err := parseICSTime(startProp.Value, zone)
	if err != nil {
		return Event{}, err
	}
	var end time.Time
	endProp := firstProperty(props, "DTEND")
	if endProp == nil {
		if allDay {
			end = start.AddDate(0, 0, 1)
		} else {
			end = start.Add(time.Hour)
		}
	} else {
		end, err = parseICSTime(endProp.Value, zoneFor(endProp.Params["TZID"], zone))
		if err != nil {
			return Event{}, err
		}
	}
	summary := "Sin título"
	if summaryProp := firstProperty(props, "SUMMARY"); summaryProp != nil {
		summary = summaryProp.Value
	}
	uid := fmt.Sprintf("evento-%d", index)
	if uidProp := firstProperty(props, "UID"); uidProp != nil {
		uid = uidProp.Value
	}
	rrule := ""
	if rruleProp := firstProperty(props, "RRULE"); rruleProp != nil {
		rrule = rruleProp.Value
	}
	exdates := make([]time.Time, 0)
	for _, prop := range props["EXDATE"] {
		exzone := zoneFor(prop.Params["TZID"], zone)
		for _, chunk := range strings.Split(prop.Value, ",") {
			if strings.TrimSpace(chunk) == "" {
				continue
			}
			stamp, err := parseICSTime(chunk, exzone)
			if err != nil {
				continue
			}
			exdates = append(exdates, stamp)
		}
	}
	return Event{
		UID:     uid,
		Summary: summary,
		Start:   start,
		End:     end,
		AllDay:  allDay,
		RRule:   rrule,
		Exdates: exdates,
	}, nil
}

func parseICS(text string) ([]Event, error) {
	defaultZone := localZone()
	calendarZone := defaultZone
	events := make([]Event, 0)
	var current map[string][]*icsProperty
	for _, line := range unfoldICS(text) {
		prop := splitProperty(line)
		if prop == nil {
			continue
		}
		if prop.Name == "BEGIN" {
			if strings.ToUpper(prop.Value) == "VEVENT" {
				current = make(map[string][]*icsProperty)
			}
			continue
		}
		if prop.Name == "END" {
			if strings.ToUpper(prop.Value) == "VEVENT" && current != nil {
				event, err := buildEvent(current, calendarZone, len(events))
				if err != nil {
					return nil, err
				}
				events = append(events, event)
				current = nil
			}
			continue
		}
		if prop.Name == "X-WR-TIMEZONE" && current == nil {
			calendarZone = zoneFor(prop.Value, defaultZone)
			continue
		}
		if current != nil {
			current[prop.Name] = append(current[prop.Name], prop)
		}
	}
	return events, nil
}

func civilDate(year int, month time.Month, day int) time.Time {
	return time.Date(year, month, day, 0, 0, 0, 0, time.UTC)
}

func dateOf(stamp time.Time) time.Time {
	year, month, day := stamp.Date()
	return civilDate(year, month, day)
}

func coveredDays(event Event) []time.Time {
	startDay := dateOf(event.Start)
	var endDay time.Time
	if event.AllDay {
		endDay = dateOf(event.End).AddDate(0, 0, -1)
	} else {
		endDay = dateOf(event.End.Add(-time.Second))
	}
	if endDay.Before(startDay) {
		endDay = startDay
	}
	days := make([]time.Time, 0)
	for day := startDay; !day.After(endDay); day = day.AddDate(0, 0, 1) {
		days = append(days, day)
	}
	return days
}

func overlapsRange(event Event, dateFrom, dateTo time.Time) bool {
	for _, day := range coveredDays(event) {
		if !day.Before(dateFrom) && !day.After(dateTo) {
			return true
		}
	}
	return false
}

// --- Recurrencias (RRULE) -------------------------------------------------

type byDaySpec struct {
	Ordinal int
	Weekday time.Weekday
}

type recurrenceRule struct {
	Freq       string
	Interval   int
	Count      int
	HasUntil   bool
	Until      time.Time
	ByDay      []byDaySpec
	ByMonthDay []int
	ByMonth    []int
	BySetPos   []int
	Wkst       time.Weekday
}

func parseWeekday(token string) (time.Weekday, bool) {
	switch token {
	case "MO":
		return time.Monday, true
	case "TU":
		return time.Tuesday, true
	case "WE":
		return time.Wednesday, true
	case "TH":
		return time.Thursday, true
	case "FR":
		return time.Friday, true
	case "SA":
		return time.Saturday, true
	case "SU":
		return time.Sunday, true
	}
	return time.Monday, false
}

func parseIntList(value string) []int {
	out := make([]int, 0)
	for _, token := range strings.Split(value, ",") {
		token = strings.TrimSpace(token)
		if token == "" {
			continue
		}
		number, err := strconv.Atoi(token)
		if err != nil {
			continue
		}
		out = append(out, number)
	}
	return out
}

func parseRule(rule string, start time.Time) recurrenceRule {
	parsed := recurrenceRule{Interval: 1, Wkst: time.Monday}
	for _, part := range strings.Split(rule, ";") {
		key, value, found := strings.Cut(part, "=")
		if !found {
			continue
		}
		key = strings.ToUpper(strings.TrimSpace(key))
		value = strings.TrimSpace(value)
		upper := strings.ToUpper(value)
		switch key {
		case "FREQ":
			parsed.Freq = upper
		case "INTERVAL":
			if number, err := strconv.Atoi(value); err == nil && number > 0 {
				parsed.Interval = number
			}
		case "COUNT":
			if number, err := strconv.Atoi(value); err == nil && number > 0 {
				parsed.Count = number
			}
		case "UNTIL":
			parsed.HasUntil = true
			parsed.Until = parseUntil(upper, start.Location())
		case "BYDAY":
			for _, token := range strings.Split(upper, ",") {
				token = strings.TrimSpace(token)
				if len(token) < 2 {
					continue
				}
				weekday, ok := parseWeekday(token[len(token)-2:])
				if !ok {
					continue
				}
				ordinal := 0
				if prefix := token[:len(token)-2]; prefix != "" {
					ordinal, _ = strconv.Atoi(prefix)
				}
				parsed.ByDay = append(parsed.ByDay, byDaySpec{
					Ordinal: ordinal,
					Weekday: weekday,
				})
			}
		case "BYMONTHDAY":
			parsed.ByMonthDay = parseIntList(value)
		case "BYMONTH":
			parsed.ByMonth = parseIntList(value)
		case "BYSETPOS":
			parsed.BySetPos = parseIntList(value)
		case "WKST":
			if weekday, ok := parseWeekday(upper); ok {
				parsed.Wkst = weekday
			}
		}
	}
	return parsed
}

func parseUntil(value string, zone *time.Location) time.Time {
	if strings.HasSuffix(value, "Z") {
		if stamp, err := time.ParseInLocation("20060102T150405", strings.TrimSuffix(value, "Z"), time.UTC); err == nil {
			return stamp
		}
	}
	if strings.Contains(value, "T") {
		if stamp, err := time.ParseInLocation("20060102T150405", value, zone); err == nil {
			return stamp
		}
	}
	if stamp, err := time.ParseInLocation("20060102", value, zone); err == nil {
		return stamp.Add(24*time.Hour - time.Second)
	}
	return time.Time{}
}

type occurrenceEmitter struct {
	rule     recurrenceRule
	after    time.Time
	beforeEx time.Time
	count    int
	results  []time.Time
	stopped  bool
}

func (emitter *occurrenceEmitter) emit(candidate time.Time) {
	if emitter.stopped {
		return
	}
	if emitter.rule.HasUntil && !emitter.rule.Until.IsZero() && candidate.After(emitter.rule.Until) {
		emitter.stopped = true
		return
	}
	if emitter.rule.Count > 0 && emitter.count >= emitter.rule.Count {
		emitter.stopped = true
		return
	}
	emitter.count++
	if candidate.Before(emitter.after) {
		return
	}
	if !candidate.Before(emitter.beforeEx) {
		emitter.stopped = true
		return
	}
	emitter.results = append(emitter.results, candidate)
}

func daysInMonth(year int, month time.Month) int {
	return time.Date(year, month+1, 0, 0, 0, 0, 0, time.UTC).Day()
}

func weekdayInMonth(year int, month time.Month, weekday time.Weekday, ordinal int) []int {
	days := daysInMonth(year, month)
	matching := make([]int, 0)
	for day := 1; day <= days; day++ {
		if time.Date(year, month, day, 0, 0, 0, 0, time.UTC).Weekday() == weekday {
			matching = append(matching, day)
		}
	}
	if ordinal == 0 {
		return matching
	}
	if ordinal > 0 {
		if ordinal <= len(matching) {
			return []int{matching[ordinal-1]}
		}
		return nil
	}
	index := len(matching) + ordinal
	if index >= 0 && index < len(matching) {
		return []int{matching[index]}
	}
	return nil
}

func monthDayNumber(year int, month time.Month, value int) int {
	days := daysInMonth(year, month)
	if value > 0 {
		return value
	}
	if value < 0 {
		return days + 1 + value
	}
	return 0
}

func containsInt(values []int, target int) bool {
	for _, value := range values {
		if value == target {
			return true
		}
	}
	return false
}

func containsWeekday(specs []byDaySpec, weekday time.Weekday) bool {
	for _, spec := range specs {
		if spec.Weekday == weekday {
			return true
		}
	}
	return false
}

func sortUniqueTimes(values []time.Time) []time.Time {
	sort.SliceStable(values, func(i, j int) bool {
		return values[i].Before(values[j])
	})
	out := make([]time.Time, 0, len(values))
	for _, value := range values {
		if len(out) > 0 && out[len(out)-1].Equal(value) {
			continue
		}
		out = append(out, value)
	}
	return out
}

func applySetPos(values []time.Time, positions []int) []time.Time {
	if len(positions) == 0 {
		return values
	}
	selected := make(map[int]bool)
	for _, position := range positions {
		var index int
		if position > 0 {
			index = position - 1
		} else if position < 0 {
			index = len(values) + position
		} else {
			continue
		}
		if index >= 0 && index < len(values) {
			selected[index] = true
		}
	}
	out := make([]time.Time, 0, len(selected))
	for index, value := range values {
		if selected[index] {
			out = append(out, value)
		}
	}
	return out
}

func atWallTime(date time.Time, start time.Time) time.Time {
	hour, minute, second := start.Clock()
	return time.Date(date.Year(), date.Month(), date.Day(),
		hour, minute, second, start.Nanosecond(), start.Location())
}

func ruleOccurrences(ruleText string, start time.Time, dateFrom, dateTo time.Time) []time.Time {
	rule := parseRule(ruleText, start)
	if rule.Freq == "" {
		return nil
	}
	after := time.Date(dateFrom.Year(), dateFrom.Month(), dateFrom.Day(), 0, 0, 0, 0, start.Location()).AddDate(0, 0, -1)
	beforeEx := time.Date(dateTo.Year(), dateTo.Month(), dateTo.Day(), 0, 0, 0, 0, start.Location()).AddDate(0, 0, 1)
	emitter := &occurrenceEmitter{
		rule:     rule,
		after:    after,
		beforeEx: beforeEx,
	}
	const maxPeriods = 200000
	switch rule.Freq {
	case "DAILY":
		day := dateOf(start)
		for period := 0; period < maxPeriods && !emitter.stopped; period++ {
			if !day.Before(dateOf(beforeEx)) {
				break
			}
			candidate := atWallTime(day, start)
			if !candidate.Before(start) {
				matches := true
				if len(rule.ByMonth) > 0 && !containsInt(rule.ByMonth, int(candidate.Month())) {
					matches = false
				}
				if matches && len(rule.ByMonthDay) > 0 {
					matches = false
					for _, value := range rule.ByMonthDay {
						if monthDayNumber(candidate.Year(), candidate.Month(), value) == candidate.Day() {
							matches = true
							break
						}
					}
				}
				if matches && len(rule.ByDay) > 0 && !containsWeekday(rule.ByDay, candidate.Weekday()) {
					matches = false
				}
				if matches {
					emitter.emit(candidate)
				}
			}
			day = day.AddDate(0, 0, rule.Interval)
		}
	case "WEEKLY":
		startDay := dateOf(start)
		offset := (int(start.Weekday()) - int(rule.Wkst) + 7) % 7
		weekStart := startDay.AddDate(0, 0, -offset)
		for period := 0; period < maxPeriods && !emitter.stopped; period++ {
			if !weekStart.Before(dateOf(beforeEx)) {
				break
			}
			weekdays := make([]time.Weekday, 0)
			if len(rule.ByDay) > 0 {
				for _, spec := range rule.ByDay {
					weekdays = append(weekdays, spec.Weekday)
				}
			} else {
				weekdays = append(weekdays, start.Weekday())
			}
			candidates := make([]time.Time, 0)
			for _, weekday := range weekdays {
				delta := (int(weekday) - int(rule.Wkst) + 7) % 7
				day := weekStart.AddDate(0, 0, delta)
				candidate := atWallTime(day, start)
				if candidate.Before(start) {
					continue
				}
				if len(rule.ByMonth) > 0 && !containsInt(rule.ByMonth, int(candidate.Month())) {
					continue
				}
				if len(rule.ByMonthDay) > 0 {
					ok := false
					for _, value := range rule.ByMonthDay {
						if monthDayNumber(candidate.Year(), candidate.Month(), value) == candidate.Day() {
							ok = true
							break
						}
					}
					if !ok {
						continue
					}
				}
				candidates = append(candidates, candidate)
			}
			candidates = sortUniqueTimes(candidates)
			candidates = applySetPos(candidates, rule.BySetPos)
			for _, candidate := range candidates {
				emitter.emit(candidate)
				if emitter.stopped {
					break
				}
			}
			weekStart = weekStart.AddDate(0, 0, rule.Interval*7)
		}
	case "MONTHLY":
		monthStart := time.Date(start.Year(), start.Month(), 1, 0, 0, 0, 0, time.UTC)
		for period := 0; period < maxPeriods && !emitter.stopped; period++ {
			if !monthStart.Before(dateOf(beforeEx)) {
				break
			}
			year, month := monthStart.Year(), monthStart.Month()
			if len(rule.ByMonth) == 0 || containsInt(rule.ByMonth, int(month)) {
				days := make([]int, 0)
				dim := daysInMonth(year, month)
				if len(rule.ByDay) > 0 {
					for _, spec := range rule.ByDay {
						days = append(days, weekdayInMonth(year, month, spec.Weekday, spec.Ordinal)...)
					}
				} else if len(rule.ByMonthDay) > 0 {
					for _, value := range rule.ByMonthDay {
						if day := monthDayNumber(year, month, value); day >= 1 && day <= dim {
							days = append(days, day)
						}
					}
				} else if start.Day() <= dim {
					days = append(days, start.Day())
				}
				if len(rule.ByMonthDay) > 0 && len(rule.ByDay) > 0 {
					filtered := make([]int, 0, len(days))
					for _, day := range days {
						for _, value := range rule.ByMonthDay {
							if monthDayNumber(year, month, value) == day {
								filtered = append(filtered, day)
								break
							}
						}
					}
					days = filtered
				}
				candidates := make([]time.Time, 0, len(days))
				for _, day := range days {
					candidate := time.Date(year, month, day,
						start.Hour(), start.Minute(), start.Second(), start.Nanosecond(), start.Location())
					if candidate.Before(start) {
						continue
					}
					candidates = append(candidates, candidate)
				}
				candidates = sortUniqueTimes(candidates)
				candidates = applySetPos(candidates, rule.BySetPos)
				for _, candidate := range candidates {
					emitter.emit(candidate)
					if emitter.stopped {
						break
					}
				}
			}
			monthStart = monthStart.AddDate(0, rule.Interval, 0)
		}
	case "YEARLY":
		for year := start.Year(); year < start.Year()+maxPeriods && !emitter.stopped; year += rule.Interval {
			yearStart := time.Date(year, time.January, 1, 0, 0, 0, 0, time.UTC)
			if !yearStart.Before(dateOf(beforeEx)) {
				break
			}
			months := make([]time.Month, 0)
			if len(rule.ByMonth) > 0 {
				for _, value := range rule.ByMonth {
					if value >= 1 && value <= 12 {
						months = append(months, time.Month(value))
					}
				}
				sort.Slice(months, func(i, j int) bool { return months[i] < months[j] })
			} else if len(rule.ByDay) > 0 || len(rule.ByMonthDay) > 0 {
				for month := time.January; month <= time.December; month++ {
					months = append(months, month)
				}
			} else {
				months = append(months, start.Month())
			}
			candidates := make([]time.Time, 0)
			for _, month := range months {
				dim := daysInMonth(year, month)
				days := make([]int, 0)
				if len(rule.ByDay) > 0 {
					for _, spec := range rule.ByDay {
						days = append(days, weekdayInMonth(year, month, spec.Weekday, spec.Ordinal)...)
					}
				} else if len(rule.ByMonthDay) > 0 {
					for _, value := range rule.ByMonthDay {
						if day := monthDayNumber(year, month, value); day >= 1 && day <= dim {
							days = append(days, day)
						}
					}
				} else if start.Day() <= dim {
					days = append(days, start.Day())
				}
				if len(rule.ByMonthDay) > 0 && len(rule.ByDay) > 0 {
					filtered := make([]int, 0, len(days))
					for _, day := range days {
						for _, value := range rule.ByMonthDay {
							if monthDayNumber(year, month, value) == day {
								filtered = append(filtered, day)
								break
							}
						}
					}
					days = filtered
				}
				for _, day := range days {
					candidate := time.Date(year, month, day,
						start.Hour(), start.Minute(), start.Second(), start.Nanosecond(), start.Location())
					if candidate.Before(start) {
						continue
					}
					candidates = append(candidates, candidate)
				}
			}
			candidates = sortUniqueTimes(candidates)
			candidates = applySetPos(candidates, rule.BySetPos)
			for _, candidate := range candidates {
				emitter.emit(candidate)
				if emitter.stopped {
					break
				}
			}
		}
	}
	return emitter.results
}

func expandEvents(events []Event, dateFrom, dateTo time.Time) []Event {
	if dateTo.Before(dateFrom) {
		return nil
	}
	expanded := make([]Event, 0)
	for _, event := range events {
		if event.RRule == "" {
			if overlapsRange(event, dateFrom, dateTo) {
				copyEvent := event
				copyEvent.RRule = ""
				copyEvent.Exdates = nil
				expanded = append(expanded, copyEvent)
			}
			continue
		}
		duration := event.End.Sub(event.Start)
		for _, occurrence := range ruleOccurrences(event.RRule, event.Start, dateFrom, dateTo) {
			excluded := false
			for _, exdate := range event.Exdates {
				if occurrence.Equal(exdate) {
					excluded = true
					break
				}
			}
			if excluded {
				continue
			}
			candidate := event
			candidate.Start = occurrence
			candidate.End = occurrence.Add(duration)
			candidate.RRule = ""
			candidate.Exdates = nil
			if overlapsRange(candidate, dateFrom, dateTo) {
				expanded = append(expanded, candidate)
			}
		}
	}
	return expanded
}

func groupByDay(events []Event) map[string][]Event {
	byDay := make(map[string][]Event)
	for _, event := range events {
		for _, day := range coveredDays(event) {
			key := day.Format("2006-01-02")
			byDay[key] = append(byDay[key], event)
		}
	}
	for day, dayEvents := range byDay {
		sort.SliceStable(dayEvents, func(i, j int) bool {
			if dayEvents[i].AllDay != dayEvents[j].AllDay {
				return dayEvents[i].AllDay
			}
			return dayEvents[i].Start.Before(dayEvents[j].Start)
		})
		byDay[day] = dayEvents
	}
	return byDay
}
