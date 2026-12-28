import QtQuick
import Quickshell
import ".."

PictureCard {
  id: root
  required property var service
  property var cfg: ({})

  readonly property var current: service && service.data ? service.data.current : null
  readonly property var daily: service && service.data ? service.data.daily : null
  readonly property bool ready: !!(current && daily && daily.temperature_2m_max)

  kind: "weather"
  onTapped: Quickshell.execDetached(["omarchy-launch-or-focus", "org.gnome.Weather", "--", "flatpak", "run", "org.gnome.Weather"])
  payload: ready ? ({
    ready: true,
    temp: current.temperature_2m,
    lo: daily.temperature_2m_min[0],
    hi: daily.temperature_2m_max[0],
    code: current.weather_code,
    day: current.is_day === 1,
    place: String(cfg && cfg.label ? cfg.label : "")
  }) : ({ ready: false })
}
