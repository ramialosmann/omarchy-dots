// node match.test.mjs — match.sample.json is Liverpool 2-1 Tottenham as the feed sent it.
import assert from "node:assert"
import { readFileSync } from "node:fs"
const here = f => readFileSync(new URL(f, import.meta.url), "utf8")
const { pick, read, change, scorer, scorers } = new Function(here("match.js") + "; return { pick, read, change, scorer, scorers }")()
const event = JSON.parse(here("match.sample.json"))

const m = read(event, "364")
assert.equal(m.us, "home"); assert.equal(m.state, "post"); assert.equal(m.minute, "FT")
assert.deepEqual([m.home.score, m.away.score], [2, 1])
assert.deepEqual(scorers(m, "home"), ["C. Gakpo 37', 83'"])
assert.deepEqual(scorers(m, "away"), ["J. Maddison 55'"])
assert.equal(scorer(m, "home").minute, "83'")

assert(m.home.logo.startsWith("https://a.espncdn.com/"))
const odd = structuredClone(event); odd.competitions[0].competitors[0].team.logo = "http://example.invalid/x.png"
assert.equal(read(odd, "364").home.logo, "", "pictures come from ESPN only")

const at = (home, away, state = "in") => ({ ...m, state, home: { ...m.home, score: home }, away: { ...m.away, score: away } })
assert.equal(change(null, at(1, 0)), null, "opening the shell mid-match announces nothing")
assert.equal(change(at(1, 0), at(1, 0)), null)
assert.deepEqual(change(at(0, 0), at(1, 0)), { kind: "goal", side: "home" })
assert.deepEqual(change(at(1, 0), at(1, 1)), { kind: "conceded", side: "away" })
assert.deepEqual(change(at(1, 1), at(1, 0)), { kind: "off", side: "away" })
assert.deepEqual(change(at(0, 0, "pre"), at(1, 0)), { kind: "goal", side: "home" }, "a goal before the first live reading")
assert.equal(read(event, "367").us, "away")
assert.deepEqual(change({ ...at(0, 0), us: "away" }, { ...at(1, 0), us: "away" }), { kind: "conceded", side: "home" })
assert.equal(scorer({ ...m, home: { ...m.home, score: 3 } }, "home"), null, "score ahead of the goal list")

const now = Date.parse("2026-12-26T18:00Z")
const ev = (id, date, state) => ({ id, date, league: { slug: "eng.1" }, competitions: [{ status: { type: { state } } }] })
const list = [ev("3", "2026-12-30T20:15Z", "pre"), ev("1", "2026-12-19T17:30Z", "post"), ev("2", "2026-12-26T17:30Z", "in")]
assert.equal(pick(list, now).id, "2")
assert.equal(pick(list.concat(ev("0", "2026-12-20T17:30Z", "in")), now).id, "2", "a stale match is skipped")
assert.equal(pick([list[1]], now), null)
console.log("ok")
