// Shared drawing kit: the tile material, text helpers, and render() which
// turns one request {kind, w, scale, theme, data} into a PNG buffer.
import { Canvas, FontLibrary, loadImage } from 'skia-canvas'
import { execFileSync } from 'node:child_process'

export const BLEED = 28          // transparent margin around a card so shadows are not clipped
const MAXH = 700                 // tallest card we draw into before cropping

const rgb = h => Array.isArray(h) ? h : [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16))
export const rgba = (h, a) => { const [r, g, b] = rgb(h); return `rgba(${r | 0},${g | 0},${b | 0},${a})` }
const mix = (a, b, t) => rgb(a).map((v, i) => v + (rgb(b)[i] - v) * t)
const lum = c => { const [r, g, b] = rgb(c); return (.2126 * r + .7152 * g + .0722 * b) / 255 }
export const mmss = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`

// Images (album art, app icons) load in the background; a widget gets null
// until one is ready, and `onImage` fires so the caller can redraw.
const images = new Map()
let onImage = () => {}
export const setImageListener = fn => { onImage = fn }
function image(src) {
  if (!src) return null
  if (!images.has(src)) {
    if (images.size > 40) images.clear()   // shortcut: crude cap, fine for one user's album art
    images.set(src, null)
    loadImage(src.startsWith('file://') ? decodeURIComponent(src.slice(7)) : src).then(img => { images.set(src, img); onImage(src) }, () => {})
  }
  return images.get(src)
}

// skia-canvas's own system lookup renders Nerd Fonts with digits and spaces
// from a fallback face, so each family is registered once from its files.
const faces = new Map()
function face(family) {
  if (!faces.has(family)) {
    let name = family
    try {
      // The shell passes the alias `monospace`; fc-list only knows real families.
      const real = execFileSync('fc-match', ['-f', '%{family[0]}', family], { encoding: 'utf8' }).trim() || family
      const files = execFileSync('fc-list', [`:family=${real}`, 'file'], { encoding: 'utf8' })
        .split('\n').map(l => l.replace(/:\s*$/, '').trim()).filter(Boolean)
      if (files.length) { name = `widget-font-${faces.size}`; FontLibrary.use(name, files) }
    } catch { /* no fontconfig: let skia-canvas resolve the name itself */ }
    faces.set(family, name)
  }
  return faces.get(family)
}

export function kit(g, T, S) {
  const text = `"${face(T.font || 'monospace')}"`
  const display = T.display ? `"${face(T.display)}"` : text   // headline font, for short text only
  const font = o => {
    // A headline font ships one weight: never ask for a faked bold or squeezed tracking.
    const head = o.display && T.display
    // shortcut: these factors suit Ndot (thin dots need size when small), make them config if another font needs others
    g.font = `${head ? 400 : o.weight || 600} ${o.size * (!head ? 1 : o.size < 30 ? 1.4 : 1.15)}px ${o.emoji ? '"Apple Color Emoji", "Noto Color Emoji"' : head ? display : text}`
    g.letterSpacing = (head ? Math.max(0, o.track || 0) : o.track || 0) + 'px'
    g.fontFeatureSettings = { tnum: true }
  }
  const k = {
    T, image,
    drop: src => images.delete(src),
    a: rgba,
    mix,
    fg: a => rgba(T.fg, a),
    // Text colour for a fill: whichever of the theme's two ends contrasts more.
    on: fill => !fill ? T.fg : Math.abs(lum(fill) - lum(T.bg)) >= Math.abs(lum(fill) - lum(T.fg)) ? T.bg : T.fg,
    tw(s, o) { font(o); return g.measureText(s).width },
    txt(s, x, y, o) {
      font(o)
      g.fillStyle = o.color || T.fg; g.textAlign = o.align || 'left'; g.textBaseline = o.base || 'alphabetic'
      g.fillText(s, x, y)
      return g.measureText(s).width
    },
    fit(s, max, o) {
      s = String(s)
      if (k.tw(s, o) <= max) return s
      while (s.length > 1 && k.tw(s + '…', o) > max) s = s.slice(0, -1)
      return s.trimEnd() + '…'
    },
    // The one material: a flat rounded-rectangle tile on a faint shadow. `fill`
    // is a colour or a gradient; without one it is the neutral dark tile.
    tile(x, y, w, h, fill, r = T.radius) {   // T.radius = Hyprland decoration:rounding
      g.save()
      g.shadowColor = 'rgba(0,0,0,.28)'; g.shadowBlur = 18 * S; g.shadowOffsetY = 6 * S
      g.fillStyle = !fill ? rgba(T.bg, .94) : typeof fill === 'object' && !Array.isArray(fill) ? fill : rgba(fill, 1)
      g.beginPath(); g.roundRect(x, y, w, h, r); g.fill(); g.restore()
      g.strokeStyle = rgba(T.fg, .08); g.lineWidth = 1; g.beginPath(); g.roundRect(x + .5, y + .5, w - 1, h - 1, Math.max(0, r - .5)); g.stroke()
    },
    dot(x, y, r, color) { g.fillStyle = color; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill() },
    bar(x, y, w, h, frac, color, track) {
      g.fillStyle = track; g.beginPath(); g.roundRect(x, y, w, h, h / 2); g.fill()
      g.fillStyle = color; g.beginPath(); g.roundRect(x, y, Math.max(h, w * Math.min(1, frac)), h, h / 2); g.fill()
    },
    round(img, x, y, d, r = d / 2, h = d) {   // image cover-fitted into a rounded box / circle
      g.save(); g.beginPath(); g.roundRect(x, y, d, h, r); g.clip()
      if (img) {
        g.imageSmoothingQuality = 'high'   // the default skips pixels when shrinking a lot: speckled fur, jagged edges
        const s = Math.max(d / img.width, h / img.height)
        g.drawImage(img, x + (d - img.width * s) / 2, y + (h - img.height * s) / 2, img.width * s, img.height * s)
      } else { g.fillStyle = rgba(T.fg, .12); g.fillRect(x, y, d, h) }
      g.restore()
    },
    tri(x, y, w, h, dir = 1) { g.beginPath(); g.moveTo(x, y - h / 2); g.lineTo(x + w * dir, y); g.lineTo(x, y + h / 2); g.closePath(); g.fill() },
  }
  return k
}

const widgets = new Map()
async function widget(kind) {
  if (!/^[a-z]+$/.test(kind)) throw new Error('bad kind ' + kind)
  if (!widgets.has(kind)) widgets.set(kind, (await import(`./widgets/${kind}.mjs`)).default)
  return widgets.get(kind)
}

// -> { png, w, h, bleed, regions }. A widget is `(k, g, w, data) => ({ h, regions? })`,
// drawing in card coordinates (0,0 = the card's top-left, w wide).
export async function render({ kind, w, scale = 1, theme, data }) {
  const draw = await widget(kind), S = scale, W = w + 2 * BLEED
  const big = new Canvas(Math.ceil(W * S), Math.ceil(MAXH * S)), g = big.getContext('2d')
  g.scale(S, S); g.translate(BLEED, BLEED)
  const { h, regions = [] } = draw(kit(g, theme, S), g, w, data || {})
  const out = new Canvas(Math.ceil(W * S), Math.ceil((h + 2 * BLEED) * S))
  out.getContext('2d').drawImage(big, 0, 0)
  return { png: out.toBufferSync('png'), w, h: Math.ceil(h), bleed: BLEED, regions }
}
