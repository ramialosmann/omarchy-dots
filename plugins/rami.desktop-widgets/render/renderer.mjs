// Widget renderer. One JSON request per stdin line, one JSON reply per stdout line:
//   in : {id, kind, w, scale, theme, data}
//   out: {id, kind, image, w, h, bleed, regions} | {id, kind, error} | {ready:true}
// Frames are PNGs in $XDG_RUNTIME_DIR/rami-widgets, shown by PictureCard.qml.
import { createInterface } from 'node:readline'
import { mkdirSync, readdirSync, unlinkSync, writeFileSync, renameSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { render, setImageListener } from './kit.mjs'

const dir = `${process.env.XDG_RUNTIME_DIR || '/tmp'}/rami-widgets`
mkdirSync(dir, { recursive: true, mode: 0o700 })
for (const f of readdirSync(dir)) unlinkSync(`${dir}/${f}`)   // frames from a previous run

const say = o => process.stdout.write(JSON.stringify(o) + '\n')
const last = new Map()   // id -> { req, hash, file }
let seq = 0

async function handle(req) {
  const { id, kind } = req
  try {
    const { png, ...frame } = await render(req)
    const hash = createHash('sha1').update(png).digest('hex'), prev = last.get(id)
    if (prev && prev.hash === hash) { prev.req = req; say({ id, kind, image: prev.file, ...frame }); return }
    const file = `${dir}/${String(id).replace(/[^\w-]/g, '_')}-${++seq}.png`
    writeFileSync(file + '.tmp', png); renameSync(file + '.tmp', file)   // never a half-written frame
    if (prev) setTimeout(() => { try { unlinkSync(prev.file) } catch {} }, 5000)
    last.set(id, { req, hash, file })
    say({ id, kind, image: file, ...frame })
  } catch (e) {
    say({ id, kind, error: String(e && e.message || e) })
  }
}

// Strictly one at a time, in arrival order.
let queue = Promise.resolve()
const push = req => { queue = queue.then(() => handle(req)) }

// An image finished loading: redraw every card (cheap; unchanged ones are not re-sent).
setImageListener(() => { for (const { req } of last.values()) push(req) })

createInterface({ input: process.stdin }).on('line', line => {
  try { push(JSON.parse(line)) } catch { /* not JSON: ignore the line */ }
}).on('close', () => process.exit(0))

say({ ready: true })
