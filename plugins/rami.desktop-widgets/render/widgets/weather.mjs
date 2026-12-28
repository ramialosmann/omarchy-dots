// data: { ready, temp, lo, hi, code (WMO), day: bool, place }
// Sky blue with a yellow sun, navy at night, unless the theme's shell.toml has a
// [weather] section (day/night = "top bottom" sky colours, text, high). Place, temperature, the condition, high and low.
const describe = (c, day) =>
  c === 0 ? [day ? '☀️' : '🌙', 'Clear'] : c <= 2 ? [day ? '⛅' : '☁️', 'Partly cloudy'] : c === 3 ? ['☁️', 'Overcast']
    : c <= 48 ? ['🌫️', 'Fog'] : c <= 57 ? ['🌧️', 'Drizzle'] : c <= 67 ? ['🌧️', 'Rain'] : c <= 77 ? ['🌨️', 'Snow']
      : c <= 82 ? ['🌧️', 'Showers'] : c <= 86 ? ['🌨️', 'Snow'] : ['⛈️', 'Storm']

export default (k, g, w, d) => {
  const H = 160, ink = k.T.weatherText || '#ffffff'
  if (!d.ready) { k.tile(0, 0, w, H); k.txt('—', w / 2, 92, { size: 40, weight: 700, align: 'center', color: k.fg(.4) }); return { h: H } }
  const sky = g.createLinearGradient(0, 0, 0, H)
  const [top, bottom] = (d.day ? k.T.weatherDay || '#1b5fae #3f8fd9' : k.T.weatherNight || '#0c1836 #27376e').split(' ')
  sky.addColorStop(0, top); sky.addColorStop(1, bottom)
  k.tile(0, 0, w, H, sky)
  const [emoji, label] = describe(Number(d.code), d.day)
  k.txt(k.fit(d.place || '', w - 60, { size: 12, weight: 700, display: true }), 16, 31, { size: 12, weight: 700, display: true, color: ink })
  k.txt(emoji, w - 16, 28, { size: 24, emoji: true, align: 'right', base: 'middle' })
  k.txt(Math.round(d.temp) + '°', 14, 84, { size: 44, weight: 700, track: -2, display: true, color: ink })
  k.txt(k.fit(label, w - 32, { size: 11, weight: 600 }), 16, 112, { size: 11, weight: 600, color: ink })
  k.txt(`H:${Math.round(d.hi)}°`, 16, 138, { size: 11, weight: 700, color: k.T.weatherHigh || '#ffd24a' })
  k.txt(`L:${Math.round(d.lo)}°`, 62, 138, { size: 11, weight: 600, color: k.a(ink, .7) })
  return { h: H, regions: [{ name: 'open', x: 0, y: 0, w, h: H }] }
}
