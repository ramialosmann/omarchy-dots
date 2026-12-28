// data: { count, tasks: [{ text, pri, tags, due, rank }] }  rank: 0 overdue, 1 today, 2 later, 3 none
// One list tile: name and open count, then each task with a priority ring,
// and its tags and due day on a second line.
export default (k, g, w, d) => {
  const T = k.T, ink = T.fg, tasks = d.tasks || []
  const H = 52 + Math.max(1, tasks.length) * 38 + 8
  k.tile(0, 0, w, H)
  k.txt('Todo', 18, 36, { size: 15, weight: 700, display: true, color: ink })
  k.txt(String(d.count || 0), w - 18, 38, { size: 22, weight: 700, display: true, color: ink, align: 'right' })
  if (!tasks.length) k.txt('All done', 18, 74, { size: 13, weight: 500, color: k.a(ink, .6) })

  const body = { size: 13, weight: 500 }, small = { size: 10.5, weight: 600 }
  tasks.forEach((t, i) => {
    const y = 52 + i * 38, col = t.pri === 'A' ? T.urgent : t.pri === 'B' ? T.yellow : t.pri === 'C' ? T.green : k.a(ink, .45)
    g.strokeStyle = col; g.lineWidth = 1.6; g.beginPath(); g.arc(25, y + 10, 6.5, 0, 7); g.stroke()
    if (t.pri === 'A') k.dot(25, y + 10, 3, col)
    k.txt(k.fit(t.text, w - 42 - 18, body), 42, y + 14.5, { ...body, color: ink })
    let x = 42
    if (t.due) x += 10 + k.txt(t.due, x, y + 29, { ...small, color: t.rank === 0 ? T.urgent : t.rank === 1 ? T.yellow : k.a(ink, .55) })
    if (t.tags) k.txt(k.fit(t.tags, w - x - 18, small), x, y + 29, { ...small, color: k.a(ink, .5) })
  })
  return { h: H, regions: [{ name: 'open', x: 0, y: 0, w, h: H }] }
}
