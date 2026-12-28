// The macOS lock screen in the bar's look (rami.menubar): date and clock at the
// top left, music card, picture, name and a small password field at the bottom.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import "../plugins/io.github.sirjul1337.lock-explorer/designs"

DesignBase {
  id: lock
  inputItem: field.input
  showMediaStrip: false   // the card below shows the music
  showPasswordToggle: !snapshotMode   // the explorer overrides allowPasswordToggle

  readonly property color ink: Commons.Color.lock.text
  readonly property var player: {
    var all = (Mpris.players ? Mpris.players.values : []).filter(function(p) { return p && p.trackTitle })
    return all.find(function(p) { return p.isPlaying }) || all[0] || null
  }

  // A theme may ship lock-quote.txt (one line under the clock) and lock-font.txt
  // (a font family: the date and that line are then set in it, in spaced capitals).
  property string quote: ""
  property string titleFont: ""
  component ThemeFile: FileView {
    property string name
    signal got(string value)
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/" + name
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: got(text().trim())
    onLoadFailed: got("")
  }
  ThemeFile { name: "lock-quote.txt"; onGot: function(value) { lock.quote = value } }
  ThemeFile { name: "lock-font.txt"; onGot: function(value) { lock.titleFont = value } }

  component Label: Text {
    textFormat: Text.PlainText
    color: lock.ink
    font.family: "Inter Variable"
    font.features: ({ "tnum": 1 })
    font.variableAxes: ({ "opsz": 28 })
    renderType: Text.CurveRendering
  }
  // The date and the quote: Inter, or the theme's font in spaced capitals.
  component Title: Label {
    property int px: 14
    property int plainWeight: Font.DemiBold
    font.pixelSize: px
    font.family: lock.titleFont || "Inter Variable"
    font.weight: lock.titleFont ? Font.Normal : plainWeight
    font.capitalization: lock.titleFont ? Font.AllUppercase : Font.MixedCase
    font.letterSpacing: lock.titleFont ? px * 0.18 : 0
  }

  Wallpaper { anchors.fill: parent; lock: lock; blur: 0; dim: 0.08; contrast: 0; vignetteTop: 0.35; vignetteMiddle: 0; vignetteBottom: 0.5 }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    onClicked: { lock.wakeRequested(); lock.forcePasswordFocus() }
    onPositionChanged: lock.wakeRequested()
  }

  // The boot screen is a still of this design (snapshotMode), so what changes stays out of it.
  Column {
    visible: !lock.snapshotMode
    x: Math.round(parent.height * 0.08)
    y: Math.round(parent.height * 0.07)
    Title {
      text: lock.date("dddd, d MMMM")
      px: Math.round(lock.height * (lock.titleFont ? 0.022 : 0.028))
    }
    Row {
      spacing: Style.spacing.lg
      Label {
        id: time
        text: lock.clock("HH:mm").split(" ")[0]
        font.pixelSize: Math.round(lock.height * 0.145)
        font.weight: Font.DemiBold
      }
      Label {
        visible: lock.twelveHour
        anchors.baseline: time.baseline
        text: lock.meridiem
        font.pixelSize: Math.round(lock.height * 0.032)
        font.weight: Font.DemiBold
      }
    }
    Title {
      visible: lock.quote !== ""
      text: lock.quote
      opacity: 0.85
      px: Math.round(lock.height * (lock.titleFont ? 0.016 : 0.022))
      plainWeight: Font.Medium
    }
  }

  Column {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Math.round(parent.height * 0.07)
    spacing: Style.spacing.xxl

    Rectangle {
      visible: !!lock.player && !lock.snapshotMode
      anchors.horizontalCenter: parent.horizontalCenter
      width: 320
      height: 48 + Style.spacing.xl * 2
      radius: Style.cornerRadius
      color: Commons.Color.background
      border.width: 1
      border.color: Util.alpha(Commons.Color.foreground, 0.10)
      Image {
        id: cover
        x: Style.spacing.xl
        anchors.verticalCenter: parent.verticalCenter
        width: 48; height: 48
        source: lock.player ? lock.player.trackArtUrl || "" : ""
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
      }
      Column {
        anchors { left: cover.right; right: parent.right; margins: Style.spacing.xxl; verticalCenter: parent.verticalCenter }
        spacing: 2
        Label { width: parent.width; elide: Text.ElideRight; color: Commons.Color.foreground; font.pixelSize: 14; font.weight: Font.DemiBold; text: lock.player ? lock.player.trackTitle : "" }
        Label { width: parent.width; elide: Text.ElideRight; color: Util.alpha(Commons.Color.foreground, 0.6); font.pixelSize: 13; text: lock.player ? lock.player.trackArtist || "" : "" }
      }
    }

    Item { width: 1; height: Style.spacing.xxl; visible: !!lock.player && !lock.snapshotMode }
    Avatar { lock: lock; width: 72; anchors.horizontalCenter: parent.horizontalCenter }
    Label { anchors.horizontalCenter: parent.horizontalCenter; text: lock.displayName; font.pixelSize: 17; font.weight: Font.DemiBold }

    PasswordField {
      id: field
      lock: lock
      anchors.horizontalCenter: parent.horizontalCenter
      width: 260
      height: 38
      radius: Style.cornerRadius
      sidePadding: Style.spacing.xxl
      showLockGlyph: false
      outlineThickness: 1
      fontScale: 0.85
      placeholder: ""   // drawn here instead, in the bar's font
      Label {
        anchors.centerIn: parent
        visible: !lock.snapshotMode && lock.passwordText === "" && !lock.errorState && !lock.authenticatingPassword
        text: lock.tr("Enter password")
        color: Commons.Color.lock.placeholder
        font.pixelSize: 14
      }
    }
  }
}
