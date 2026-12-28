import QtQuick
import Quickshell
import Quickshell.Io
import "match.js" as Logic

// The followed team's match, for the island: from 30 minutes before kick-off to 10 after full time.
// Data is ESPN's public score feed; it is asked for scores only, nothing about this machine is sent.
Item {
  id: root

  // Off until shell.json has "bar": { "footballTeam": "<id>" }. ESPN's team id: https://site.api.espn.com/apis/site/v2/sports/soccer/eng.1/teams
  property string team: ""
  readonly property string feed: "https://site.api.espn.com/apis/site/v2/sports/soccer/"

  property var fixture: null   // { id, league, start }
  property var game: null      // Logic.read(), while it is on show
  readonly property bool showing: !!game
  property double endedAt: 0

  // "goal" | "conceded" | "off", with its side, for the seconds it is announced.
  property var moment: null
  signal announced(string kind)
  Timer { id: momentTimer; interval: 10000; onTriggered: root.moment = null }

  readonly property string headline: {
    if (!moment || !game) return ""
    if (moment.kind === "off") return "Goal ruled out"
    var g = Logic.scorer(game, moment.side)
    return (moment.kind === "goal" ? "GOAL!" : game[moment.side].name + " score") + (g ? "  " + g.who + " " + g.minute : "")
  }
  readonly property string clock: !game ? "" : game.state === "pre" ? Qt.formatDateTime(new Date(game.start), "h:mm AP") : game.minute
  function scorers(side) { return game ? Logic.scorers(game, side) : [] }

  function apply(next) {
    var news = Logic.change(game, next)
    game = next
    if (!news) return
    moment = news
    momentTimer.restart()
    announced(news.kind)
  }

  // ---- the feed. A failed request changes nothing; the next tick asks again.
  function get(path, done) {
    var x = new XMLHttpRequest()
    x.onreadystatechange = function() {
      if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200) return
      try { done(JSON.parse(x.responseText)) } catch (e) { console.warn("match:", path, e) }
    }
    x.open("GET", feed + path)
    x.send()
  }
  property double lookedUp: 0
  // Upcoming and played matches are separate lists, and one in progress may be in either.
  function lookup() {
    lookedUp = Date.now()
    get("all/teams/" + team + "/schedule?fixture=true", function(next) {
      root.get("all/teams/" + root.team + "/schedule", function(played) {   // a callback sees only what `root.` names
        root.fixture = Logic.pick((next.events || []).concat(played.events || []), Date.now())
      })
    })
  }
  function refresh() {
    var f = fixture
    get(f.league + "/scoreboard/" + f.id, function(event) {
      if (root.fixture !== f || replayTimer.running) return
      var next = Logic.read(event, root.team)
      if (next.state === "post" && !root.game) { root.fixture = null; return }
      if (next.state === "post" && !root.endedAt) root.endedAt = Date.now()
      root.apply(next)
    })
  }
  // Compares clock times rather than counting ticks: a timer stands still while the laptop sleeps.
  Timer {
    interval: root.showing ? 20000 : 60000
    repeat: true; running: root.team !== "" && !replayTimer.running; triggeredOnStart: true
    onTriggered: {
      var now = Date.now()
      if (root.endedAt && now - root.endedAt > 600000) { root.game = null; root.fixture = null; root.endedAt = 0; root.lookedUp = 0 }
      // Looked up again every 6 hours (kick-offs move), and every 10 minutes while there is nothing.
      if (!root.showing && now - root.lookedUp > (root.fixture ? 21600000 : 600000)) root.lookup()
      if (root.fixture && !root.endedAt && now > root.fixture.start - 1800000) root.refresh()
    }
  }

  // ---- `omarchy-shell island replay`: a finished match in a minute, to see and hear it.
  property var steps: []
  function replay() {
    if (showing) return
    var full = Logic.read(JSON.parse(sample.text()), team || "364")
    var at = function(n, state, minute) {
      var goals = full.goals.slice(0, n), m = Object.assign({}, full, { state: state, minute: minute, goals: goals })
      ;["home", "away"].forEach(function(s) { m[s] = Object.assign({}, full[s], { score: goals.filter(function(g) { return g.side === s }).length }) })
      return m
    }
    steps = [at(0, "in", "1'")].concat(full.goals.map(function(g, i) { return at(i + 1, "in", g.minute) }), [at(full.goals.length, "post", "FT"), null])
    replayTimer.start()
  }
  Timer {
    id: replayTimer
    interval: 13000; repeat: true; triggeredOnStart: true
    onTriggered: {
      var next = root.steps[0]
      root.steps = root.steps.slice(1)
      if (next) root.apply(next)
      else { root.game = null; stop() }
    }
  }
  FileView { id: sample; path: Qt.resolvedUrl("match.sample.json").toString().replace("file://", ""); blockLoading: true }
}
