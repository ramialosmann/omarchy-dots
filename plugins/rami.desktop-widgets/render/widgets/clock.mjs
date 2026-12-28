// data: { h: 0-23, m: 0-59, s: 0-59 }
// Square analog clock (ported from cards/AnalogClockCard.qml): ticks line the
// tile's edges like a ruler and each hand's length follows its angle, so the
// tips travel along a square instead of a circle.
export default (k, g, w, d) => {
  const T = k.T, H = w, pad = 6, cx = w / 2, cy = H / 2, hw = w / 2 - pad, hh = H / 2 - pad, r = Math.min(hw, hh)
  k.tile(0, 0, w, H)
  // Distance from the centre to a rectangle of half-sides hx × hy along `deg` (0 = 12 o'clock).
  const toRect = (hx, hy, deg) => {
    const a = deg * Math.PI / 180, s = Math.abs(Math.sin(a)), c = Math.abs(Math.cos(a))
    return Math.min(s > 1e-6 ? hx / s : 1e9, c > 1e-6 ? hy / c : 1e9)
  }
  g.lineCap = 'round'
  for (let i = 0; i < 60; i++) {
    const deg = i * 6, a = deg * Math.PI / 180, major = i % 5 === 0, ex = hw - 3, ey = hh - 3
    const dist = toRect(ex, ey, deg), px = cx + Math.sin(a) * dist, py = cy - Math.cos(a) * dist, len = major ? 7 : 3
    const sa = Math.abs(Math.sin(a)), ca = Math.abs(Math.cos(a))
    const vertical = (ca > 1e-6 ? ey / ca : 1e9) <= (sa > 1e-6 ? ex / sa : 1e9)   // hits the top/bottom edge
    g.strokeStyle = k.fg(major ? .6 : .22); g.lineWidth = major ? 2 : 1
    g.beginPath(); g.moveTo(px, py)
    g.lineTo(px + (vertical ? 0 : -Math.sign(Math.sin(a)) * len), py + (vertical ? Math.sign(Math.cos(a)) * len : 0)); g.stroke()
  }
  for (const n of [12, 3, 6, 9]) {   // cardinal hours only; the major ticks mark the rest
    const a = n * Math.PI / 6, rn = toRect(hw - r * .3, hh - r * .3, n * 30)
    k.txt(String(n), cx + Math.sin(a) * rn, cy - Math.cos(a) * rn, { size: Math.round(r * .19), weight: 600, display: true, color: k.fg(.92), align: 'center', base: 'middle' })
  }
  k.txt(d.h < 12 ? 'AM' : 'PM', cx, cy + r * .28 + 8, { size: 10, weight: 600, track: 1, color: k.fg(.5), align: 'center' })

  const hand = (deg, frac, tail, width, color) => {
    const a = deg * Math.PI / 180, len = toRect(hw * frac, hh * frac, deg)
    g.strokeStyle = color; g.lineWidth = width
    g.beginPath(); g.moveTo(cx - Math.sin(a) * tail, cy + Math.cos(a) * tail); g.lineTo(cx + Math.sin(a) * len, cy - Math.cos(a) * len); g.stroke()
  }
  const s = d.s || 0
  hand((d.h % 12) * 30 + d.m * .5, .5, r * .08, 5, T.fg)
  hand(d.m * 6 + s * .1, .76, r * .08, 3.5, T.fg)
  hand(s * 6, .86, r * .18, 1.5, T.accent)
  k.dot(cx, cy, 4.5, T.fg); k.dot(cx, cy, 2.5, T.accent)
  return { h: H, regions: [{ name: 'open', x: 0, y: 0, w, h: H }] }
}
