// data: { mode: idle | pick | run | done, left, total (seconds), presets: [minutes], blink }
// A ring that drains. Tapping walks: idle -> pick a length -> run -> done -> idle.
import { mmss } from '../kit.mjs'

export default (k, g, w, d) => {
  const H = 160, cx = w / 2, cy = H / 2, R = 56
  k.tile(0, 0, w, H)
  const all = [{ name: 'tap', x: 0, y: 0, w, h: H }]

  if (d.mode === 'pick') {
    // 3 x 2 lengths; a tap outside them falls through to `tap` and cancels
    const pad = 12, gap = 8, cw = (w - 2 * pad - 2 * gap) / 3, ch = (H - 2 * pad - gap) / 2
    return { h: H, regions: all.concat((d.presets || []).slice(0, 6).map((m, i) => {
      const x = pad + (i % 3) * (cw + gap), y = pad + Math.floor(i / 3) * (ch + gap)
      g.fillStyle = k.fg(.09); g.beginPath(); g.roundRect(x, y, cw, ch, 12); g.fill()
      k.txt(String(m), x + cw / 2, y + ch / 2 - 5, { size: 15, weight: 700, display: true, align: 'center', base: 'middle' })
      k.txt('min', x + cw / 2, y + ch - 10, { size: 8.5, weight: 600, align: 'center', color: k.fg(.5) })
      return { name: 'm' + m, x, y, w: cw, h: ch }
    })) }
  }

  const run = d.mode === 'run', done = d.mode === 'done'
  g.lineWidth = 4; g.lineCap = 'round'
  g.strokeStyle = k.fg(.12); g.beginPath(); g.arc(cx, cy, R, 0, 7); g.stroke()
  const part = done ? 1 : run && d.total ? d.left / d.total : 0
  if (part > 0) {
    g.strokeStyle = k.fg(done && d.blink ? .35 : 1)
    g.beginPath(); g.arc(cx, cy, R, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * part); g.stroke()
  }
  k.txt(run ? mmss(d.left) : done ? 'DONE' : 'TIMER', cx, cy - 4, { size: run ? 19 : 15, weight: 700, display: true, align: 'center', base: 'middle' })
  k.txt(run || done ? Math.round(d.total / 60) + ' min' : 'tap to set', cx, cy + 22, { size: 9.5, weight: 600, align: 'center', color: k.fg(.5) })
  return { h: H, regions: all }
}
