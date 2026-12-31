.pragma library

// Pure list operations. A task is { id, text, done, start, reminded }; open
// tasks come first. `start` is local wall time, "2027-01-31T15:00", or "" for
// none, and `reminded` is set once its reminder has gone out.
var maxTasks = 500
var maxLength = 300

function clean(text) {
  return String(text).replace(/\s+/g, " ").trim().slice(0, maxLength)
}

function sorted(tasks) {
  return tasks.filter(function(t) { return !t.done })
    .concat(tasks.filter(function(t) { return t.done }))
}

// The tasks in a file's contents, or null when it isn't a task list.
function parse(contents) {
  if (String(contents).trim() === "") return []
  var data
  try { data = JSON.parse(contents) } catch (e) { return null }
  if (!Array.isArray(data)) return null
  var tasks = []
  for (var i = 0; i < data.length && tasks.length < maxTasks; i++) {
    var item = data[i]
    if (!item || typeof item.text !== "string") continue
    var text = clean(item.text)
    if (text === "") continue
    var id = item.id
    if (!(Number.isInteger(id) && id > 0 && id < 1e9) || tasks.some(function(t) { return t.id === id })) id = 0
    tasks.push({
      id: id, text: text, done: item.done === true,
      start: startMs(item.start) === null ? "" : item.start,
      reminded: item.reminded === true
    })
  }
  // Tasks written by hand have no id yet.
  tasks.forEach(function(t) { if (!t.id) t.id = nextId(tasks) })
  return sorted(tasks)
}

function serialize(tasks) {
  return JSON.stringify(tasks.map(function(t) {
    return { id: t.id, text: t.text, done: t.done, start: t.start, reminded: t.reminded }
  }), null, 2) + "\n"
}

function nextId(tasks) {
  return tasks.reduce(function(max, t) { return Math.max(max, t.id) }, 0) + 1
}

function openCount(tasks) {
  return tasks.filter(function(t) { return !t.done }).length
}

// Null when there is nothing to add or no room for it.
function add(tasks, text, start) {
  text = clean(text)
  if (text === "" || tasks.length >= maxTasks) return null
  return [{ id: nextId(tasks), text: text, done: false, start: start || "", reminded: false }].concat(tasks)
}

function toggle(tasks, id) {
  return sorted(tasks.map(function(t) {
    return t.id === id ? change(t, { done: !t.done }) : t
  }))
}

function change(task, values) {
  return Object.assign({}, task, values)
}

// A new start arms the reminder again; the same one leaves it as it was.
function edit(tasks, id, text, start) {
  text = clean(text)
  if (text === "") return null
  return tasks.map(function(t) {
    if (t.id !== id) return t
    return change(t, { text: text, start: start, reminded: start === t.start && t.reminded })
  })
}

// ---- Start times

function pad(n) { return (n < 10 ? "0" : "") + n }

function dateKey(date) {
  return date.getFullYear() + "-" + pad(date.getMonth() + 1) + "-" + pad(date.getDate())
}

// Milliseconds for a stored start, or null when it isn't a real date and time.
function startMs(start) {
  var m = /^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)$/.exec(typeof start === "string" ? start : "")
  if (!m || +m[4] > 23 || +m[5] > 59) return null
  var date = new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5])
  return dateKey(date) === start.slice(0, 10) ? date.getTime() : null
}

// "2027-01-31", "today", "tomorrow", "fri" or "+3" as a date key, or null.
function parseDate(text, now) {
  var value = text.trim().toLowerCase()
  var days = -1
  if (/^\d{4}-\d\d-\d\d$/.test(value)) return startMs(value + "T12:00") === null ? null : value
  if (value === "today") days = 0
  else if (value === "tomorrow") days = 1
  else if (/^\+\d{1,3}$/.test(value)) days = Number(value)
  else if (value.length >= 3) {
    var names = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    for (var i = 0; i < 7; i++)
      if (names[i].indexOf(value) === 0) days = (i - now.getDay() + 7) % 7 || 7
  }
  if (days < 0) return null
  return dateKey(new Date(now.getFullYear(), now.getMonth(), now.getDate() + days, 12))
}

// "15:00", "9", "930", "3pm" or "3:30 pm" as "HH:MM", or null.
function parseTime(text) {
  var m = /^(\d{1,2})(?:[:.]?(\d\d))?\s*(am|pm)?$/.exec(text.trim().toLowerCase())
  if (!m) return null
  var hour = +m[1], minute = +(m[2] || 0)
  if (m[3]) {
    if (hour < 1 || hour > 12) return null
    hour = hour % 12 + (m[3] === "pm" ? 12 : 0)
  }
  // 24:00 is the end of the day; resolve() makes it 00:00 on the next.
  if (hour === 24 && minute === 0 && !m[3]) return "24:00"
  return hour > 23 || minute > 59 ? null : pad(hour) + ":" + pad(minute)
}

// What the date and time fields mean: { start, error }. A date alone starts at
// 09:00; a time alone is the next time the clock shows it.
function resolve(dateText, timeText, now) {
  var noDate = dateText.trim() === "", noTime = timeText.trim() === ""
  if (noDate && noTime) return { start: "", error: "" }
  var date = parseDate(noDate ? "today" : dateText, now)
  if (!date) return { start: "", error: "badDate" }
  var time = noTime ? "09:00" : parseTime(timeText)
  if (!time) return { start: "", error: "badTime" }
  if (time === "24:00") {
    date = addDays(date, 1)
    time = "00:00"
  }
  var start = date + "T" + time
  if (startMs(start) === null) return { start: "", error: "badTime" }
  if (startMs(start) <= now.getTime()) {
    if (!noDate) return { start: start, error: "past" }
    start = parseDate("tomorrow", now) + "T" + time
  }
  return { start: start, error: "" }
}

function waiting(tasks) {
  return tasks.filter(function(t) { return !t.done && t.start !== "" && !t.reminded })
}

function due(tasks, now) {
  return waiting(tasks).filter(function(t) { return startMs(t.start) <= now })
}

function markReminded(tasks, dueTasks) {
  return tasks.map(function(t) {
    return dueTasks.indexOf(t) === -1 ? t : change(t, { reminded: true })
  })
}

// How long to sleep before looking again: up to the next start, but at most
// 30 seconds, since a timer stands still while the computer is suspended.
function nextCheck(tasks, now) {
  return waiting(tasks).reduce(function(ms, t) {
    return Math.max(50, Math.min(ms, startMs(t.start) - now))
  }, 30000)
}

function remove(tasks, id) {
  return tasks.filter(function(t) { return t.id !== id })
}

function clearDone(tasks) {
  return tasks.filter(function(t) { return !t.done })
}

// ---- Calendar

// Noon, so a day never slips when the clocks change.
function keyDate(key) {
  return new Date(+key.slice(0, 4), +key.slice(5, 7) - 1, +key.slice(8, 10), 12)
}

function addDays(key, days) {
  var date = keyDate(key)
  date.setDate(date.getDate() + days)
  return dateKey(date)
}

// The same day of another month, or that month's last day if it is shorter.
function addMonths(key, months) {
  var date = keyDate(key), day = date.getDate()
  date.setDate(1)
  date.setMonth(date.getMonth() + months)
  var last = new Date(date.getFullYear(), date.getMonth() + 1, 0, 12).getDate()
  date.setDate(Math.min(day, last))
  return dateKey(date)
}

// Six weeks of days around the key's month, so its height never changes.
function monthGrid(key, firstDayOfWeek) {
  var first = key.slice(0, 8) + "01"
  var start = addDays(first, -((keyDate(first).getDay() - firstDayOfWeek + 7) % 7))
  var days = []
  for (var i = 0; i < 42; i++) days.push(addDays(start, i))
  return days
}

// ---- What the date and time fields accept while typing

var dateWords = ["today", "tomorrow", "sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

// Whether the text is, or could still become, something parseDate reads.
function allowsDate(text) {
  var value = text.toLowerCase()
  if (/^\+\d{0,3}$/.test(value)) return true
  if (/^\d{0,4}(-(0|1|0[1-9]|1[0-2])?(-([0-3]|0[1-9]|[12]\d|3[01])?)?)?$/.test(value)) return true
  return dateWords.some(function(word) { return word.indexOf(value) === 0 })
}

// The same for parseTime.
function allowsTime(text) {
  var value = text.toLowerCase()
  if (value === "") return true
  var m = /^(\d{1,4})(?:[:.](\d{0,2}))?( ?(?:[ap]m?)?)$/.exec(value)
  if (!m) return false
  var digits = m[1], minutes = m[2]
  if (/[ap]/.test(m[3])) return parseTime(value.replace(/ ?[ap]m?$/, "am")) !== null
  var hour = Number(digits.slice(0, 2))
  if (minutes !== undefined)
    return digits.length <= 2 && hour <= 24 && /^([0-5]\d?)?$/.test(minutes) && (hour < 24 || Number(minutes) === 0)
  if (digits.length === 1) return true
  // "93" can only go on to be 9:3x, and "245" is 2:45.
  if (digits.length === 2) return hour <= 24 || digits[1] <= "5"
  if (digits.length === 3) return digits[1] <= "5" || (hour < 24 && digits[2] <= "5")
  return parseTime(digits) !== null
}

// What a field should hold after an edit. Only added text is checked, so
// deleting always works; the separators go in by themselves.
function editedDate(text, previous) {
  if (text.length <= previous.length) return text
  var m = /^(\d{4})-?(\d{1,2})$/.exec(text) || /^(\d{4})-(\d\d)-?(\d{1,2})$/.exec(text)
  var split = m ? m.slice(1).join("-") : text
  return allowsDate(split) ? split : previous
}

function editedTime(text, previous) {
  if (text.length <= previous.length) return text
  if (!allowsTime(text)) return previous
  return /^\d{4}$/.test(text) ? text.slice(0, 2) + ":" + text.slice(2) : text
}

// The date a day after the one in the field, for a time of 24:00, or null when
// the field doesn't hold a date.
function dayAfter(dateText, now) {
  var date = parseDate(dateText.trim() === "" ? "today" : dateText, now)
  return date ? addDays(date, 1) : null
}
