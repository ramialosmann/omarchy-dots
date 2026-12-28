import QtQuick
import Quickshell
import Qt.labs.folderlistmodel
import ".."

// One picture a day from a folder (config.json gallery.folder). The folder is
// watched, so pictures added or removed show up without a restart.
PictureCard {
  id: card

  property var cfg: ({})
  readonly property string shown: String(cfg.folder || "~/Pictures")
  readonly property string dir: shown.replace(/^~/, Quickshell.env("HOME"))
  // Days since the epoch in local time, so the picture changes at midnight.
  readonly property int day: Math.floor((clock.date.getTime() - clock.date.getTimezoneOffset() * 60000) / 86400000)

  kind: "gallery"
  payload: ({
    src: files.count > 0 ? String(files.get(index, "filePath")) : "",
    hint: shown
  })

  SystemClock { id: clock; precision: SystemClock.Hours }

  // A click shows another picture, at random, until midnight brings the next day's.
  property int pick: -1
  readonly property int index: pick >= 0 && pick < files.count ? pick : day % Math.max(1, files.count)
  onDayChanged: pick = -1
  onTapped: if (files.count > 1) pick = (index + 1 + Math.floor(Math.random() * (files.count - 1))) % files.count
  // Right click: all of them in the image viewer, starting at the one shown.
  // Omarchy 4.6 replaced imv with Omaview; its file list is the playlist, so rotate it to start here.
  onRightTapped: {
    var list = ["omaview", "open"]
    for (var i = 0; i < files.count; i++) list.push(String(files.get((index + i) % files.count, "filePath")))
    Quickshell.execDetached(list)
  }

  // A folder created, or swapped for another, after startup is not being watched.
  // While nothing is listed, look again every 30 s; once pictures show up this stops.
  property bool look: true
  Timer {
    interval: 30000; repeat: true; running: files.count === 0
    onTriggered: { card.look = false; card.look = true }
  }

  FolderListModel {
    id: files
    folder: card.look ? "file://" + card.dir : ""
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
    caseSensitive: false
    showDirs: false
    sortField: FolderListModel.Name
  }
}
