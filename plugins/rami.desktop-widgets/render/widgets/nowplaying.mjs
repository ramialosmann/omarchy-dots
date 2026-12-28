// data: { title, artist, art (url), pos, len (seconds), playing }
// Album art, track text, transport controls and a progress line.
import { mmss } from '../kit.mjs'

export default (k, g, w, d) => {
  const T = k.T, H = 160, img = k.image(d.art), ink = T.fg
  k.tile(0, 0, w, H)
  k.round(img, 16, 16, 92, 12)
  const tx = 124, max = w - tx - 16, ti = { size: 15, weight: 700, display: true }, ar = { size: 12, weight: 500 }
  k.txt(k.fit(d.title, max, ti), tx, 40, { ...ti, color: ink })
  k.txt(k.fit(d.artist || '', max, ar), tx, 59, { ...ar, color: k.a(ink, .7) })

  const y = 90, s = 12, c = tx + 46
  g.fillStyle = ink
  k.tri(c - 38 + s * .35, y, s * .6, s * .8, -1); k.tri(c - 38 + s * .9, y, s * .6, s * .8, -1)
  if (d.playing) { g.fillRect(c - s * .45, y - s * .55, s * .32, s * 1.1); g.fillRect(c + s * .13, y - s * .55, s * .32, s * 1.1) }
  else k.tri(c - s * .4, y, s * .95, s * 1.1)
  k.tri(c + 38 - s * .9, y, s * .6, s * .8); k.tri(c + 38 - s * .35, y, s * .6, s * .8)

  if (d.len > 0) {
    k.bar(16, 127, w - 32, 3, d.pos / d.len, ink, k.a(ink, .25))
    k.txt(mmss(d.pos), 16, 147, { size: 10, weight: 600, color: k.a(ink, .7) })
    k.txt(mmss(d.len), w - 16, 147, { size: 10, weight: 600, color: k.a(ink, .7), align: 'right' })
  }
  const hit = (name, x) => ({ name, x: x - 19, y: y - 17, w: 38, h: 34 })
  return { h: H, regions: [{ name: 'toggle', x: 16, y: 16, w: 92, h: 92 }, hit('prev', c - 38), hit('toggle', c), hit('next', c + 38)] }
}
