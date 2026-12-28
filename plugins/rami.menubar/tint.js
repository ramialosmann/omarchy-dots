// Picture (album cover or wallpaper) -> colours for the bar and the borders.
// pick() finds its two main colours; gradient() sets them to fixed luminances,
// so the notch's text reads the same over any picture, and returns { stops:
// [5 colours, evenly spaced], border }, or null for none.
function chroma(c) { return Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b) }

function hue(c) {
  var max = Math.max(c.r, c.g, c.b), d = chroma(c)
  return max === c.r ? ((c.g - c.b) / d + 6) % 6 : max === c.g ? (c.b - c.r) / d + 2 : (c.r - c.g) / d + 4
}

function luminance(c) {
  function lin(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
}

function hsl(h, s, l) {
  function channel(n) {
    var k = (n + h * 2) % 12
    return l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1))
  }
  return { r: channel(0), g: channel(8), b: channel(4) }
}

// Same hue, a little more vivid but capped, lightness searched until the luminance fits.
function lit(c, target) {
  var l = (Math.max(c.r, c.g, c.b) + Math.min(c.r, c.g, c.b)) / 2
  var s = Math.min(0.65, Math.max(0.3, 1.2 * chroma(c) / (1 - Math.abs(2 * l - 1))))
  var h = hue(c), lo = 0, hi = 1
  for (var i = 0; i < 20; i++) {
    var mid = (lo + hi) / 2
    if (luminance(hsl(h, s, mid)) < target) lo = mid; else hi = mid
  }
  return hsl(h, s, lo)
}

// Blend in OKLab: even steps to the eye, no muddy middle between two hues.
function toLab(c) {
  function lin(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
  var r = lin(c.r), g = lin(c.g), b = lin(c.b)
  var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
          1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
          0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s]
}
function fromLab(o) {
  function gam(v) { v = Math.min(1, Math.max(0, v)); return v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055 }
  var l = Math.pow(o[0] + 0.3963377774 * o[1] + 0.2158037573 * o[2], 3)
  var m = Math.pow(o[0] - 0.1055613458 * o[1] - 0.0638541728 * o[2], 3)
  var s = Math.pow(o[0] - 0.0894841775 * o[1] - 1.2914855480 * o[2], 3)
  return { r: gam(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
           g: gam(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
           b: gam(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s) }
}
function mix(a, b, t) {
  var x = toLab(a), y = toLab(b)
  return fromLab([x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t])
}

// Picture -> its two main colours. `hex` is a 48x48 RGB thumbnail. Every pixel
// votes for its hue, weighted by how colourful and bright it looks (OKLab) and
// how close to the centre it is. A hue that sits along the picture's edge is
// background (sky, a wall) and loses votes for it.
// Returns [main, second] as {r,g,b}, or [] for a picture with no real colour.
function pick(hex) {
  var N = 48, BINS = 36, votes = [], sums = [], all = [], edge = []
  if (hex.length < N * N * 6) return []
  for (var b = 0; b < BINS; b++) { votes.push(0); all.push(0); edge.push(0); sums.push([0, 0, 0, 0]) }
  var total = 0
  for (var i = 0; i < N * N; i++) {
    var v = parseInt(hex.substr(i * 6, 6), 16)
    var o = toLab({ r: (v >> 16) / 255, g: ((v >> 8) & 255) / 255, b: (v & 255) / 255 })
    var c = Math.sqrt(o[1] * o[1] + o[2] * o[2])
    if (c < 0.025) continue
    var x = (i % N + 0.5) / N - 0.5, y = (Math.floor(i / N) + 0.5) / N - 0.5
    var w = c * o[0] * o[0] * (0.05 + Math.exp(-(x * x + y * y) / 0.08))
    var bin = Math.floor((Math.atan2(o[2], o[1]) / (2 * Math.PI) + 1) * BINS) % BINS
    votes[bin] += w; all[bin] += c; total += c
    if (Math.max(Math.abs(x), Math.abs(y)) > 0.36) edge[bin] += c
    var s = sums[bin], k = w * c   // the average leans to the vivid pixels
    s[0] += o[0] * k; s[1] += o[1] * k; s[2] += o[2] * k; s[3] += k
  }
  if (total / (N * N) < 0.004) return []

  // A hue is its bin and two neighbours each side (50 degrees).
  function around(j) { return [-2, -1, 0, 1, 2].map(function(d) { return (j + d + BINS) % BINS }) }
  function sum(list, j) { return around(j).reduce(function(t, n) { return t + list[n] }, 0) }
  function score(j) {
    var seen = sum(all, j), inside = seen ? 1 - sum(edge, j) / seen : 0
    return sum(votes, j) * inside
  }
  function color(j) {
    var t = [0, 0, 0, 0]
    around(j).forEach(function(n) { for (var q = 0; q < 4; q++) t[q] += sums[n][q] })
    return fromLab([t[0] / t[3], t[1] / t[3], t[2] / t[3]])
  }
  function best(allowed) {
    var top = -1
    for (var j = 0; j < BINS; j++) if (allowed(j) && (top < 0 || score(j) > score(top))) top = j
    return top
  }
  var first = best(function() { return true })
  var second = best(function(j) { var d = Math.abs(j - first); return Math.min(d, BINS - d) >= 6 })   // 60+ degrees apart
  return [color(first), color(score(second) > 0.12 * score(first) ? second : first)]
}

// `bg` is the theme's background: a dark theme gets a dark version of the
// cover, a light one a pale version, and the far end melts into `bg`.
function gradient(picked, bg) {
  if (!picked.length) return null
  var dark = luminance(bg) < 0.18, first = picked[0], second = picked[1]
  var a = lit(first, dark ? 0.015 : 0.75)
  var b = mix(lit(second, dark ? 0.009 : 0.80), a, 0.25)
  var c = mix(b, bg, 0.7)
  return { stops: [a, mix(a, b, 0.5), b, mix(b, c, 0.5), c], border: lit(first, dark ? 0.10 : 0.28) }
}
