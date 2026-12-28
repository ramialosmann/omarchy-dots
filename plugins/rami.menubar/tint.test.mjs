// node tint.test.mjs
import assert from "node:assert"
import { readFileSync } from "node:fs"
const { gradient, luminance, hue, mix, pick } = new Function(
  readFileSync(new URL("tint.js", import.meta.url), "utf8") + "; return { gradient, luminance, hue, mix, pick }")()
const rgb = (r, g, b) => ({ r: r / 255, g: g / 255, b: b / 255 })
const contrast = (a, b) => { const [x, y] = [luminance(a), luminance(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05) }

const night = rgb(16, 15, 15), day = rgb(250, 248, 240)
assert.equal(gradient([], night), null)
// 48x48 thumbnails: a middle square on a surround
const thumb = (mid, out) => Array.from({ length: 2304 }, (_, i) => Math.abs(i % 48 - 24) < 12 && Math.abs((i / 48 | 0) - 24) < 12 ? mid : out).join("")
assert.deepEqual(pick(thumb("eeeeee", "202020")), [])
assert.deepEqual(pick("12ab"), [])
const doom = pick(thumb("4a7a28", "2030a0"))
assert(doom[0].g > doom[0].b && doom[1].b > doom[1].g, "the subject beats a bigger, bluer background")
const plain = pick(thumb("b03020", "b03020"))
assert(plain[0].r > plain[0].b)
const all = [rgb(255, 0, 0), rgb(0, 90, 0), rgb(10, 10, 120), rgb(255, 255, 150), rgb(200, 0, 200), rgb(0, 180, 180)]
for (const c of all) for (const dark of [true, false]) {
  const g = gradient([c, c], dark ? night : day), text = dark ? rgb(248, 235, 227) : rgb(20, 20, 20)
  assert.equal(g.stops.length, 5)
  assert(Math.abs(hue(g.stops[0]) - hue(c)) < 0.01)
  for (const s of g.stops) {
    for (const v of [s.r, s.g, s.b]) assert(v >= 0 && v <= 1)
    assert(contrast(s, text) > 6, "text must stay readable")
  }
}
const two = gradient([rgb(200, 30, 30), rgb(30, 60, 160)], night)
assert(two.stops[0].r > two.stops[0].b && two.stops[2].b > two.stops[2].r)
const same = mix(rgb(120, 30, 60), rgb(0, 0, 0), 0)
assert(Math.abs(same.r - 120 / 255) < 0.002 && Math.abs(same.b - 60 / 255) < 0.002)
console.log("ok")
