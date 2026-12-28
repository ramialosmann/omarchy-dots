// data: { devices: [{ name, percent, charging, type }] }  type: laptop|headphones|mouse|keyboard|phone|other
// Four ring slots, one per device, empty slots left as faint rings.
const icons = { laptop: '💻', headphones: '🎧', mouse: '🖱️', keyboard: '⌨️', phone: '📱', other: '🔋' }

export default (k, g, w, d) => {
  const T = k.T, H = 160, slot = (w - 24) / 4, R = 25
  k.tile(0, 0, w, H)
  for (let i = 0; i < 4; i++) {
    const dev = (d.devices || [])[i], cx = 12 + slot * (i + .5), cy = 60
    g.lineWidth = 5; g.lineCap = 'round'
    g.strokeStyle = k.fg(dev ? .14 : .07); g.beginPath(); g.arc(cx, cy, R, 0, 7); g.stroke()
    if (!dev) continue
    g.strokeStyle = dev.percent <= 20 && !dev.charging ? T.urgent : T.green
    g.beginPath(); g.arc(cx, cy, R, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(.02, dev.percent / 100)); g.stroke()
    k.txt(dev.charging ? '⚡' : icons[dev.type] || icons.other, cx, cy + 1, { size: 17, emoji: true, align: 'center', base: 'middle' })
    k.txt(dev.percent + '%', cx, 116, { size: 14, weight: 700, display: true, align: 'center' })
    k.txt(k.fit(dev.name, slot - 6, { size: 9.5, weight: 600 }), cx, 134, { size: 9.5, weight: 600, color: k.fg(.5), align: 'center' })
  }
  return { h: H }
}
