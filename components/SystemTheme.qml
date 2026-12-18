import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../ThemeColors.js" as ThemeColors

QtObject {
  id: root

  property color green: Commons.Color.accent
  property color yellow: Commons.Color.accent

  function applyColors(raw) {
    var greenValue = ThemeColors.green(raw)
    var yellowValue = ThemeColors.yellow(raw)
    green = greenValue === "" ? Commons.Color.accent : greenValue
    yellow = yellowValue === "" ? Commons.Color.accent : yellowValue
  }

  property FileView colorsFile: FileView {
    id: colorsFile
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onLoaded: root.applyColors(text())
    onFileChanged: reload()
    onLoadFailed: {
      root.green = Commons.Color.accent
      root.yellow = Commons.Color.accent
    }
  }

  property Connections colorChanges: Connections {
    target: Commons.Color
    function onAccentChanged() { colorsFile.reload() }
  }
}
