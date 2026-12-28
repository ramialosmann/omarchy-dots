pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import ".."

// Claude Code token spend in the rolling window, with a countdown to when
// the oldest message in it ages out, plus a 24h sparkline.
//
// This is measured spend, not Anthropic's rate-limit percentage — that
// number exists only in API response headers which are never written to
// disk. The card is labelled accordingly and shows no invented percentage.
Card {
  id: root

  required property var service

  readonly property var block: service.block
  readonly property var week: service.week
  readonly property bool ready: !!(block && week) && service.error === ""

  dimmed: !ready

  SystemClock {
    id: clock
    precision: SystemClock.Seconds
  }

  function compact(n) {
    var v = Number(n) || 0
    if (v >= 1e9) return (v / 1e9).toFixed(1) + "B"
    if (v >= 1e6) return (v / 1e6).toFixed(1) + "M"
    if (v >= 1e3) return (v / 1e3).toFixed(0) + "K"
    return String(v)
  }

  // Returns a whole phrase, not a duration: "clears in " + "window clear"
  // reads as nonsense at the moment the window empties.
  readonly property string countdown: {
    if (!ready || !block.resetsAt) return "—"
    var left = block.resetsAt * 1000 - clock.date.getTime()
    if (left <= 0) return "window clear"
    var h = Math.floor(left / 3600000)
    var m = Math.floor((left % 3600000) / 60000)
    return "clears in " + (h > 0 ? h + "h " + m + "m" : m + "m")
  }

  readonly property int peakHour: {
    var bars = service.hourly
    var max = 0
    for (var i = 0; i < bars.length; i++) if (bars[i] > max) max = bars[i]
    return max
  }

  ColumnLayout {
    width: parent.width
    spacing: Style.spacing.xs

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.spacing.sm

      Text {
        renderType: Text.CurveRendering
        Layout.fillWidth: true
        text: root.service.data
          ? root.service.data.windowHours + "H WINDOW"
          : "CLAUDE"
        color: Util.alpha(Color.foreground, 0.62)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.letterSpacing: 1.2
      }

      Text {
        renderType: Text.CurveRendering
        text: "✦"
        color: Color.accent
        font.pixelSize: Style.font.iconSmall
      }
    }

    // Stacked rather than side by side: at one grid column the figure and
    // the countdown do not fit on a single line.
    Text {
      renderType: Text.CurveRendering
      Layout.fillWidth: true
      text: root.ready ? root.compact(root.block.total) : "—"
      color: Color.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.display
      font.weight: Font.DemiBold
      elide: Text.ElideRight
    }

    Text {
      renderType: Text.CurveRendering
      Layout.fillWidth: true
      text: root.ready ? root.countdown : ""
      color: Util.alpha(Color.foreground, 0.62)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      elide: Text.ElideRight
    }

    // 24h sparkline, oldest bar on the left.
    RowLayout {
      Layout.fillWidth: true
      Layout.topMargin: Style.spacing.xs
      Layout.preferredHeight: 26
      spacing: 2

      Repeater {
        model: root.service.hourly

        Rectangle {
          required property var modelData
          required property int index

          Layout.fillWidth: true
          Layout.preferredHeight: 26
          Layout.alignment: Qt.AlignBottom

          color: "transparent"

          Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            radius: 1
            // Floor at 2px so an idle hour still reads as a bar, not a gap.
            height: root.peakHour > 0
              ? Math.max(2, 26 * (Number(parent.modelData) / root.peakHour))
              : 2
            color: parent.index === 23
              ? Color.accent
              : Util.alpha(Color.foreground, 0.28)
          }
        }
      }
    }

    Text {
      renderType: Text.CurveRendering
      Layout.topMargin: Style.spacing.xs
      text: root.ready
        ? "week " + root.compact(root.week.total)
          + " · out " + root.compact(root.block.output)
        : (root.service.error !== "" ? root.service.error : "reading transcripts…")
      color: Util.alpha(Color.foreground, 0.55)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      elide: Text.ElideRight
      Layout.fillWidth: true
    }
  }
}
