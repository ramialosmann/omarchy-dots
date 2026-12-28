// The followed team's football match, read from ESPN's public score feed. Used by Match.qml, tested by match.test.mjs.

// The match to follow out of the team's schedule: the one being played, else the next.
// A match counts as over 4 hours after kick-off, whatever the feed says.
function pick(events, now) {
  return events.map(function(e) {
    return { id: e.id, league: e.league.slug, start: Date.parse(e.date), state: e.competitions[0].status.type.state }
  }).filter(function(m) { return m.state !== "post" && m.start > now - 4 * 3600000 })
    .sort(function(a, b) { return a.start - b.start })[0] || null
}

// One match: { state: "pre" | "in" | "post", minute, start, us: "home" | "away", home, away, goals }
function read(event, team) {
  var game = event.competitions[0], out = { state: event.status.type.state, minute: event.status.type.shortDetail || "", start: Date.parse(event.date), us: "home" }
  game.competitors.forEach(function(c) {
    out[c.homeAway] = { id: c.team.id, name: c.team.shortDisplayName || c.team.displayName, short: c.team.abbreviation, logo: /^https:\/\/a\.espncdn\.com\//.test(c.team.logo) ? c.team.logo : "",
                        score: Number(c.score) || 0, pens: c.shootoutScore === undefined ? -1 : Number(c.shootoutScore) }
    if (c.team.id === team) out.us = c.homeAway
  })
  out.goals = (game.details || []).filter(function(d) { return d.scoringPlay && !d.shootout }).map(function(d) {
    var who = (d.athletesInvolved || [])[0]
    return { side: d.team.id === out.home.id ? "home" : "away", minute: d.clock.displayValue,
             who: (who ? who.shortName || who.displayName : "Goal") + (d.ownGoal ? " (OG)" : d.penaltyKick ? " (P)" : "") }
  })
  return out
}

// What to announce between two readings: { kind: "goal" | "conceded" | "off", side } or null.
function change(before, after) {
  if (!before || before.state === "pre" && after.state === "pre") return null
  var them = after.us === "home" ? "away" : "home"
  if (after[after.us].score > before[after.us].score) return { kind: "goal", side: after.us }
  if (after[them].score > before[them].score) return { kind: "conceded", side: them }
  if (after[after.us].score < before[after.us].score) return { kind: "off", side: after.us }
  if (after[them].score < before[them].score) return { kind: "off", side: them }
  return null
}

// The scorer, once the feed has them: the score often changes a little earlier than the list of goals.
function scorer(match, side) {
  var goals = match.goals.filter(function(g) { return g.side === side })
  return goals.length === match[side].score && goals.length ? goals[goals.length - 1] : null
}

// "C. Gakpo 37', 83'" per scorer, in order.
function scorers(match, side) {
  var names = [], minutes = {}
  match.goals.forEach(function(g) {
    if (g.side !== side) return
    if (!minutes[g.who]) { minutes[g.who] = []; names.push(g.who) }
    minutes[g.who].push(g.minute)
  })
  return names.map(function(n) { return n + " " + minutes[n].join(", ") })
}
