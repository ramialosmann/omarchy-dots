// data: { running }   A small switch tile.
export default (k, g, w, d) => {
  const T = k.T, H = 76, ink = T.fg
  k.tile(0, 0, w, H)
  k.round(k.image('/usr/share/icons/hicolor/512x512/apps/localsend.png'), 14, 20, 36)
  k.txt(k.fit('LocalSend', w - 60 - 12, { size: 12, weight: 700 }), 60, 35, { size: 12, weight: 700, color: ink })
  k.txt(d.running ? 'Ready' : 'Off', 60, 52, { size: 10.5, weight: 600, color: k.a(ink, .6) })
  return { h: H, regions: [{ name: 'open', x: 0, y: 0, w, h: H }] }
}
