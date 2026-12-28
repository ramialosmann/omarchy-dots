// Self-check for feeds/ics.js (a QML JS file, so it is loaded the way QML sees it).
//   node feeds/ics.test.mjs
import { readFileSync } from 'node:fs'
import vm from 'node:vm'
import assert from 'node:assert'

const ctx = {}
vm.runInNewContext(readFileSync(new URL('./ics.js', import.meta.url), 'utf8'), ctx)
const local = (...a) => new Date(...a).getTime()
const ev = (...lines) => ['BEGIN:VEVENT', ...lines, 'END:VEVENT'].join('\r\n')
const occ = (text, from = local(2026, 11, 1), to = local(2027, 11, 31)) =>
  JSON.parse(JSON.stringify(ctx.occurrences(text, from, to)))   // vm-realm arrays fail deepStrictEqual's prototype check
const days = list => list.map(e => { const d = new Date(e.start); return `${d.getMonth() + 1}/${d.getDate()} ${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')} ${e.title}` })

// One-offs, folding, escapes, alarms, cancelled, UTC + DURATION, all-day.
const singles = occ(['BEGIN:VCALENDAR', 'BEGIN:VTIMEZONE', 'BEGIN:STANDARD', 'DTSTART:20251026T000000', 'RRULE:FREQ=YEARLY;BYMONTH=10;BYDAY=-1SU', 'END:STANDARD', 'END:VTIMEZONE',
  ev('DTSTART;TZID=Europe/Berlin:20261209T123000', 'DTEND;TZID=Europe/Berlin:20261209T133000', 'SUMMARY:Chatbot\\, with a folded long', '  title', 'BEGIN:VALARM', 'SUMMARY:alarm', 'END:VALARM'),
  ev('DTSTART;VALUE=DATE:20261208', 'SUMMARY:Holiday'),
  ev('DTSTART:20261210T080000Z', 'DURATION:PT1H30M', 'SUMMARY:UTC call'),
  ev('DTSTART:20261211T080000', 'STATUS:CANCELLED', 'SUMMARY:Gone'),
  ev('DTSTART:20261101T080000', 'SUMMARY:Last month'),
  ev('DTSTART:20290101T080000', 'SUMMARY:Far off'),
  'END:VCALENDAR'].join('\r\n'))
assert.deepStrictEqual(singles.map(e => e.title), ['Holiday', 'Chatbot, with a folded long title', 'UTC call', 'Far off'])
assert.deepStrictEqual(singles[0], { title: 'Holiday', start: local(2026, 11, 8), end: local(2026, 11, 9), allDay: true, link: '' })
assert.strictEqual(singles[1].end - singles[1].start, 3600000)
assert.strictEqual(singles[2].start, Date.UTC(2026, 11, 10, 8))
assert.strictEqual(singles[2].end - singles[2].start, 90 * 60000)

// Weekly on two days, COUNT, an EXDATE (still counted) and one moved instance.
assert.deepStrictEqual(days(occ([
  ev('UID:w', 'DTSTART;TZID=Europe/Berlin:20261207T100000', 'DTEND;TZID=Europe/Berlin:20261207T103000', 'RRULE:FREQ=WEEKLY;BYDAY=MO,WE;COUNT=5', 'EXDATE;TZID=Europe/Berlin:20261209T100000', 'SUMMARY:Standup'),
  ev('UID:w', 'RECURRENCE-ID;TZID=Europe/Berlin:20261214T100000', 'DTSTART;TZID=Europe/Berlin:20261215T110000', 'DTEND;TZID=Europe/Berlin:20261215T113000', 'SUMMARY:Standup (moved)'),
].join('\r\n'))), ['12/7 10:00 Standup', '12/15 11:00 Standup (moved)', '12/16 10:00 Standup', '12/21 10:00 Standup'])

// Last Friday monthly with UNTIL; the 31st skips short months; every other week from WKST=SU.
assert.deepStrictEqual(days(occ(ev('DTSTART:20261225T090000', 'RRULE:FREQ=MONTHLY;BYDAY=-1FR;UNTIL=20270301T000000Z', 'SUMMARY:Review'))),
  ['12/25 9:00 Review', '1/29 9:00 Review', '2/26 9:00 Review'])
assert.deepStrictEqual(days(occ(ev('DTSTART:20261231T090000', 'RRULE:FREQ=MONTHLY;BYMONTHDAY=31;COUNT=3', 'SUMMARY:Rent'))),
  ['12/31 9:00 Rent', '1/31 9:00 Rent', '3/31 9:00 Rent'])
assert.deepStrictEqual(days(occ(ev('DTSTART:20261206T140000', 'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=SU,TU;WKST=SU;COUNT=4', 'SUMMARY:Gym'))),
  ['12/6 14:00 Gym', '12/8 14:00 Gym', '12/20 14:00 Gym', '12/22 14:00 Gym'])

// A years-old series still reaches the window; the window clips both ends.
assert.deepStrictEqual(days(occ(ev('DTSTART;VALUE=DATE:20200310', 'RRULE:FREQ=YEARLY', 'SUMMARY:Birthday'))), ['3/10 0:00 Birthday'])
assert.deepStrictEqual(days(occ(ev('DTSTART:20240102T080000', 'RRULE:FREQ=DAILY;INTERVAL=2', 'SUMMARY:Pill'), local(2026, 11, 1), local(2026, 11, 6))),
  ['12/1 8:00 Pill', '12/3 8:00 Pill', '12/5 8:00 Pill'])
// Second Tuesday, via BYSETPOS.
assert.deepStrictEqual(days(occ(ev('DTSTART:20261208T170000', 'RRULE:FREQ=MONTHLY;BYDAY=TU;BYSETPOS=2;COUNT=2', 'SUMMARY:Club'))),
  ['12/8 17:00 Club', '1/12 17:00 Club'])
assert.deepStrictEqual(occ(''), [])
// The join link: the conferencing field wins, then the first http(s) address in the text; nothing else.
const link = (...lines) => occ(ev('DTSTART:20261208T170000', 'SUMMARY:x', ...lines))[0].link
assert.strictEqual(link('LOCATION:Room 2', 'X-GOOGLE-CONFERENCE:https://meet.google.com/abc-defg-hij'), 'https://meet.google.com/abc-defg-hij')
assert.strictEqual(link('DESCRIPTION:Join here: https://us04web.zoom.us/j/123?pwd=x\\nSee you'), 'https://us04web.zoom.us/j/123?pwd=x')
assert.strictEqual(link('LOCATION:javascript:alert(1)'), '')
console.log('ics ok')
