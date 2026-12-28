// data: { y, m (0-11), d, event: { title, when, rel, soon } | null }
// Today's date on the left; on the right the next event, when it is and how long until it.
export default (k, g, w, d) => {
  const T = k.T, H = 160, ink = T.fg, e = d.event, date = new Date(d.y, d.m, d.d), x = 142, tw = w - x - 18
  const name = o => date.toLocaleDateString('en-US', o).toUpperCase()
  k.tile(0, 0, w, H)
  k.txt(name({ weekday: 'long' }), 18, 31, { size: 11, display: true, track: 1, color: k.a(ink, .6) })
  k.txt(String(d.d), 15, 92, { size: 50, display: true, color: ink })
  k.txt(name({ month: 'long' }), 18, 136, { size: 9, weight: 600, track: 1, color: k.a(ink, .4) })
  g.fillStyle = k.a(ink, .1); g.fillRect(124, 22, 1, H - 44)

  k.txt('UP NEXT', x, 31, { size: 9, weight: 700, track: 1, color: k.a(ink, .4) })
  const regions = [{ name: 'open', x: 0, y: 0, w, h: H }]
  if (!e) { k.txt('Nothing coming up', x, 58, { size: 12, weight: 500, color: k.a(ink, .5) }); return { h: H, regions } }
  const title = { size: 13.5, weight: 600 }
  // The title on up to two lines; only the second is cut short.
  const words = String(e.title).split(' ')
  let l = ''
  while (words.length && k.tw((l + ' ' + words[0]).trim(), title) <= tw) l = (l + ' ' + words.shift()).trim()
  const lines = !words.length ? [l] : l ? [l, k.fit(words.join(' '), tw, title)] : [k.fit(e.title, tw, title)]
  lines.forEach((s, i) => k.txt(s, x, 58 + i * 17, { ...title, color: ink }))
  k.txt(k.fit(e.when, tw, { size: 10.5, weight: 500 }), x, 62 + lines.length * 17, { size: 10.5, weight: 500, color: k.a(ink, .5) })
  k.txt(String(e.rel).toUpperCase(), x, 138, { size: 12, display: true, track: 1, color: e.soon ? T.accent : ink })
  return { h: H, regions }
}
