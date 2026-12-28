// data: { unread, mails: [{ from, subject, when }] }
// One tile: name and new count, then sender, time and subject per message.
export default (k, g, w, d) => {
  const T = k.T, ink = T.fg, mails = d.mails || []
  const H = 52 + Math.max(1, mails.length) * 42 + 6
  k.tile(0, 0, w, H)
  k.txt('Mail', 18, 36, { size: 15, weight: 700, display: true, color: ink })
  k.txt(d.unread > 0 ? d.unread + ' new' : 'Inbox zero', w - 18, 36, { size: 11, weight: 700, color: k.a(ink, .7), align: 'right' })
  if (!mails.length) k.txt('Nothing recent', 18, 76, { size: 13, weight: 500, color: k.a(ink, .6) })

  const from = { size: 13, weight: 700 }, when = { size: 10, weight: 600 }, subj = { size: 11.5, weight: 500 }
  mails.forEach((m, i) => {
    const y = 52 + i * 42, ww = k.tw(m.when, when)
    k.dot(31, y + 17, 13, k.a(ink, .16))
    k.txt((m.from.trim()[0] || '?').toUpperCase(), 31, y + 18, { size: 12, weight: 700, color: ink, align: 'center', base: 'middle' })
    k.txt(k.fit(m.from, w - 54 - 18 - ww - 8, from), 54, y + 14, { ...from, color: ink })
    k.txt(m.when, w - 18, y + 14, { ...when, color: k.a(ink, .55), align: 'right' })
    k.txt(k.fit(m.subject, w - 54 - 18, subj), 54, y + 30, { ...subj, color: k.a(ink, .7) })
  })
  return { h: H, regions: [{ name: 'open', x: 0, y: 0, w, h: H }] }
}
