// data: { src (file path of today's picture), hint (the folder, shown while it is empty) }   region `pic`: the whole picture
// The picture fills the tile.
import { Canvas } from 'skia-canvas'

// Pictures shrunk once, by path: a phone photo is ~50 MB decoded, the copy a few MB.
// One per path, not one in all: each screen's tile can show a different picture.
const thumbs = new Map()
export default (k, g, w, d) => {
  const H = 160
  k.tile(0, 0, w, H)
  const img = d.src && !thumbs.has(d.src) ? k.image(d.src) : null
  if (img) {
    const s = Math.min(1, 800 / Math.min(img.width, img.height))
    const pic = new Canvas(Math.round(img.width * s), Math.round(img.height * s)), c = pic.getContext('2d')
    c.imageSmoothingQuality = 'high'; c.drawImage(img, 0, 0, pic.width, pic.height)
    thumbs.set(d.src, pic); k.drop(d.src)
    if (thumbs.size > 6) thumbs.delete(thumbs.keys().next().value)   // oldest first
  }
  // While a new picture loads, keep the last one up instead of a blank tile.
  const thumb = thumbs.get(d.src) || (d.src && [...thumbs.values()].pop())
  if (thumb) k.round(thumb, 0, 0, w, k.T.radius, H)
  else if (!d.src) {
    k.txt('EMPTY', w / 2, 76, { size: 14, weight: 700, display: true, align: 'center', color: k.fg(.7) })
    k.txt(k.fit('add pictures to', w - 20, { size: 9.5 }), w / 2, 100, { size: 9.5, align: 'center', color: k.fg(.45) })
    k.txt(k.fit(d.hint || '', w - 20, { size: 9.5 }), w / 2, 114, { size: 9.5, align: 'center', color: k.fg(.45) })
  }
  return { h: H, regions: thumb ? [{ name: 'pic', x: 0, y: 0, w, h: H }] : [] }
}
