// Minimal iCalendar reader for the calendar feed: every occurrence that overlaps [from, to) as
// [{ title, start, end, allDay, link }] (ms; link = the meeting's http(s) address or ""), sorted by start. Recurrences are expanded (RRULE with
// DAILY/WEEKLY/MONTHLY/YEARLY, INTERVAL, COUNT, UNTIL, BYDAY incl. 2TU / -1FR, BYMONTHDAY,
// BYMONTH, BYSETPOS, WKST; RDATE; EXDATE; moved/cancelled instances via RECURRENCE-ID).
// One-off events have no upper bound, so a far-off meeting still shows as "next".
// Plain JS so Node can test it (feeds/ics.test.mjs).
// shortcut: TZID times are read as the system's local time (no VTIMEZONE maths); upgrade if
// invites from other time zones start landing at the wrong hour.

var DAY = 86400000, WD = { SU: 0, MO: 1, TU: 2, WE: 3, TH: 4, FR: 5, SA: 6 }

function fields(v) {
  var m = /^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)(Z?))?/.exec(v || "")
  return m ? { y: +m[1], m: m[2] - 1, d: +m[3], h: +(m[4] || 0), mi: +(m[5] || 0), s: +(m[6] || 0), utc: !!m[7], date: !m[4] } : null
}
// The wall-clock time of `f` on another day (days may overflow; Date normalises them).
function at(f, y, m, d) { return f.utc ? Date.UTC(y, m, d, f.h, f.mi, f.s) : new Date(y, m, d, f.h, f.mi, f.s).getTime() }
function stamp(v) { var f = fields(v); return f ? at(f, f.y, f.m, f.d) : NaN }
function ymd(y, m, d) { var t = new Date(Date.UTC(y, m, d)); return [t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate()] }
function wday(y, m, d) { return new Date(Date.UTC(y, m, d)).getUTCDay() }
function daysIn(y, m) { return new Date(Date.UTC(y, m + 1, 0)).getUTCDate() }
function nums(v) { return v ? v.split(",").map(Number) : null }

function rule(v) {
  var r = {}
  String(v).split(";").forEach(function(kv) { var i = kv.indexOf("="); if (i > 0) r[kv.slice(0, i).toUpperCase()] = kv.slice(i + 1) })
  var u = fields(r.UNTIL)
  return {
    freq: r.FREQ, interval: Math.max(1, +r.INTERVAL || 1), count: r.COUNT ? +r.COUNT : Infinity,
    until: !u ? Infinity : u.date ? stamp(r.UNTIL) + DAY - 1 : stamp(r.UNTIL),
    byday: r.BYDAY ? r.BYDAY.split(",").map(function(s) {
      var m = /^([+-]?\d*)([A-Z]{2})$/.exec(s.trim())
      return m && m[2] in WD ? { n: +m[1] || 0, wd: WD[m[2]] } : null
    }).filter(Boolean) : null,
    bymonthday: nums(r.BYMONTHDAY), bymonth: nums(r.BYMONTH), bysetpos: nums(r.BYSETPOS),
    wkst: r.WKST in WD ? WD[r.WKST] : 1
  }
}

// Days of one month a MONTHLY/YEARLY rule lands on.
function monthDays(y, m, r, f) {
  var n = daysIn(y, m), out = []
  if (r.bymonthday) {
    r.bymonthday.forEach(function(d) { d = d < 0 ? n + d + 1 : d; if (d >= 1 && d <= n) out.push(d) })
    if (r.byday) out = out.filter(function(d) { return r.byday.some(function(b) { return b.wd === wday(y, m, d) }) })
  } else if (r.byday) {
    r.byday.forEach(function(b) {
      var all = []
      for (var d = 1; d <= n; d++) if (wday(y, m, d) === b.wd) all.push(d)
      if (!b.n) out = out.concat(all)
      else { var pick = b.n > 0 ? all[b.n - 1] : all[all.length + b.n]; if (pick) out.push(pick) }
    })
  } else if (f.d <= n) out.push(f.d)
  return out.map(function(d) { return [y, m, d] })
}

// Calls emit(start) for each occurrence of a recurring event, in order, until `to`.
function expand(f, start, r, to, emit) {
  var count = 0, first = wday(f.y, f.m, f.d)
  for (var k = 0; k < 5000; k++) {
    var days = []
    if (r.freq === "DAILY") days = [ymd(f.y, f.m, f.d + k * r.interval)]
    else if (r.freq === "WEEKLY") {
      var week = f.d - (first - r.wkst + 7) % 7 + k * 7 * r.interval
      days = (r.byday ? r.byday.map(function(b) { return b.wd }) : [first]).map(function(wd) {
        return ymd(f.y, f.m, week + (wd - r.wkst + 7) % 7)
      })
    } else if (r.freq === "MONTHLY") {
      var mo = ymd(f.y, f.m + k * r.interval, 1)
      days = monthDays(mo[0], mo[1], r, f)
    } else if (r.freq === "YEARLY") {
      (r.bymonth ? r.bymonth.map(function(x) { return x - 1 }) : [f.m]).forEach(function(m) {
        days = days.concat(monthDays(f.y + k * r.interval, m, r, f))
      })
    } else return
    days = days.filter(function(d) {
      return (!r.bymonth || r.bymonth.indexOf(d[1] + 1) >= 0)
        && (r.freq !== "DAILY" || ((!r.byday || r.byday.some(function(b) { return b.wd === wday(d[0], d[1], d[2]) }))
          && (!r.bymonthday || r.bymonthday.indexOf(d[2]) >= 0)))
    })
    var times = days.map(function(d) { return at(f, d[0], d[1], d[2]) })
      .sort(function(a, b) { return a - b })
      .filter(function(t, i, a) { return i === 0 || t !== a[i - 1] })
    if (r.bysetpos) times = r.bysetpos.map(function(p) { return times[p > 0 ? p - 1 : times.length + p] }).filter(function(t) { return t !== undefined })
    for (var i = 0; i < times.length; i++) {
      if (times[i] < start) continue
      if (times[i] > r.until || count >= r.count || times[i] >= to) return
      count++
      emit(times[i])
    }
  }
}

function occurrences(text, from, to) {
  var events = [], moved = {}, out = []
  var blocks = String(text || "").replace(/\r?\n[ \t]/g, "").split("BEGIN:VEVENT").slice(1)
  for (var i = 0; i < blocks.length; i++) {
    var body = blocks[i].split("END:VEVENT")[0].replace(/BEGIN:VALARM[\s\S]*?END:VALARM/g, "")
    var p = { EXDATE: [], RDATE: [] }, lines = body.split(/\r?\n/)
    for (var j = 0; j < lines.length; j++) {
      var m = /^([A-Z-]+)(?:;[^:]*)?:(.*)$/.exec(lines[j])
      if (!m) continue
      if (m[1] === "EXDATE" || m[1] === "RDATE") p[m[1]] = p[m[1]].concat(m[2].split(","))
      else if (!(m[1] in p)) p[m[1]] = m[2]
    }
    var f = fields(p.DTSTART)
    if (!f) continue
    var start = at(f, f.y, f.m, f.d)
    var end = p.DTEND ? stamp(p.DTEND) : p.DURATION ? start + duration(p.DURATION) : start + (f.date ? DAY : 0)
    var ev = { p: p, f: f, start: start, dur: isNaN(end) ? 0 : Math.max(0, end - start),
               title: String(p.SUMMARY || "Untitled").replace(/\\n/gi, " ").replace(/\\([,;\\])/g, "$1") }
    if (p["RECURRENCE-ID"]) moved[(p.UID || "") + "|" + stamp(p["RECURRENCE-ID"])] = true
    events.push(ev)
  }
  events.forEach(function(ev) {
    if (ev.p.STATUS === "CANCELLED") return
    var add = function(s) { if (s + Math.max(ev.dur, 1) > from) out.push({ title: ev.title, start: s, end: s + ev.dur, allDay: ev.f.date, link: link(ev.p) }) }
    if (!ev.p.RRULE || ev.p["RECURRENCE-ID"]) { add(ev.start); return }
    var ex = {}
    ev.p.EXDATE.forEach(function(v) { ex[stamp(v)] = true })
    var keep = function(s) { return !ex[s] && !moved[(ev.p.UID || "") + "|" + s] }
    expand(ev.f, ev.start, rule(ev.p.RRULE), to, function(s) { if (keep(s)) add(s) })
    ev.p.RDATE.forEach(function(v) { var s = stamp(v); if (!isNaN(s) && s < to && keep(s)) add(s) })
  })
  return out.sort(function(a, b) { return a.start - b.start })
}

// Where to join: Teams' and Google's own fields first, then any address in the location or the text.
// Only http(s), and cut at the first character an address cannot hold, since invites are other people's text.
function link(p) {
  var m = /https?:\/\/[^\s"<>\\]+/.exec([p["X-MICROSOFT-SKYPETEAMSMEETINGURL"], p["X-GOOGLE-CONFERENCE"], p.URL, p.LOCATION, p.DESCRIPTION].join(" "))
  return m ? m[0] : ""
}

function duration(v) {
  var m = /^P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/.exec(v || "")
  if (!m) return 0
  return ((((+(m[1] || 0) * 7 + +(m[2] || 0)) * 24 + +(m[3] || 0)) * 60 + +(m[4] || 0)) * 60 + +(m[5] || 0)) * 1000
}
