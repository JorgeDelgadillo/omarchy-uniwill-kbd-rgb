import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "jdelgadillo.kbd-rgb"
  ipcTarget: "jdelgadillo.kbd-rgb"

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string helperBin: Quickshell.env("HOME") + "/.local/bin/kbd-rgb"

  property bool available: true
  property bool writable: true
  property string mode: "theme"
  property string activeHex: "#667dbb"
  property string customHex: "#667dbb"
  property string themeHex: "#667dbb"
  property int brightness: 4
  property int maxBrightness: 4
  property bool rainbow: false
  property bool rainbowAvailable: true

  property int rVal: 102
  property int gVal: 125
  property int bVal: 187

  readonly property bool syncTheme: mode === "theme"
  readonly property color previewColor: Qt.rgba(rVal / 255, gVal / 255, bVal / 255, 1)

  readonly property var presetColors: [
    "#ff2a2a",
    "#ff7b00",
    "#ffd000",
    "#28d160",
    "#00d4ff",
    "#2962ff",
    "#8e44ff",
    "#ff2ea6",
    "#ffffff",
    "#ffe0b2"
  ]

  function clamp255(v) {
    return Math.max(0, Math.min(255, Math.round(v)))
  }

  function toHex2(n) {
    var s = clamp255(n).toString(16)
    return s.length < 2 ? "0" + s : s
  }

  function rgbToHex(r, g, b) {
    return "#" + toHex2(r) + toHex2(g) + toHex2(b)
  }

  function parseHexIntoSliders(hex) {
    if (!hex || hex.length < 7 || hex.charAt(0) !== "#") return
    var r = parseInt(hex.slice(1, 3), 16)
    var g = parseInt(hex.slice(3, 5), 16)
    var b = parseInt(hex.slice(5, 7), 16)
    if (!isNaN(r) && !isNaN(g) && !isNaN(b)) {
      rVal = r
      gVal = g
      bVal = b
    }
  }

  function statusSubtitle() {
    if (!available) return strings.t("status.unavailable")
    if (brightness <= 0) return strings.t("status.off")
    if (rainbow) return strings.t("status.rainbow")
    if (syncTheme) return strings.t("status.theme")
    return strings.t("status.custom")
  }

  function applyStatusJson(raw) {
    var trimmed = String(raw || "").trim()
    if (!trimmed) return
    try {
      var data = JSON.parse(trimmed)
      if (data.error) return
      available = !!data.available
      writable = !!data.writable
      mode = data.mode === "custom" ? "custom" : "theme"
      activeHex = String(data.color || "#667dbb").toLowerCase()
      customHex = String(data.customColor || activeHex).toLowerCase()
      themeHex = String(data.themeColor || "#667dbb").toLowerCase()
      brightness = Number(data.brightness !== undefined ? data.brightness : 4)
      maxBrightness = Math.max(1, Number(data.maxBrightness || 4))
      rainbow = !!data.rainbow
      rainbowAvailable = !!data.rainbowAvailable
      if (!rgbDebounce.running) {
        parseHexIntoSliders(activeHex)
      }
    } catch (e) {
      // Ignore malformed output from transient process exits.
    }
  }

  function refresh() {
    if (statusProc.running) return
    statusProc.command = [helperBin, "status"]
    statusProc.running = true
  }

  function runCommand(args) {
    if (actionProc.running) {
      pendingArgs = args
      return
    }
    actionProc.command = [helperBin].concat(args)
    actionProc.running = true
  }

  property var pendingArgs: null

  function setCustomColor(hex) {
    mode = "custom"
    rainbow = false
    activeHex = hex.toLowerCase()
    customHex = activeHex
    parseHexIntoSliders(activeHex)
    runCommand(["set-color", activeHex])
  }

  function toggleThemeSync() {
    if (syncTheme) {
      mode = "custom"
      runCommand(["set-mode", "custom"])
    } else {
      mode = "theme"
      rainbow = false
      activeHex = themeHex
      parseHexIntoSliders(activeHex)
      runCommand(["sync-theme"])
    }
  }

  function setBrightnessLevel(level) {
    var clamped = Math.max(0, Math.min(maxBrightness, Math.round(level)))
    brightness = clamped
    runCommand(["set-brightness", String(clamped)])
  }

  function toggleRainbow() {
    var next = !rainbow
    rainbow = next
    runCommand(["set-rainbow", next ? "1" : "0"])
  }

  Component.onCompleted: refresh()

  onOpenedChanged: {
    if (opened) refresh()
  }

  // Re-sync hardware keyboard color live whenever Omarchy switches themes.
  Connections {
    target: Commons.Color
    function onAccentChanged() {
      themeSyncTimer.restart()
    }
  }

  Timer {
    id: themeSyncTimer
    interval: 250
    repeat: false
    onTriggered: {
      if (root.syncTheme && !root.rainbow) {
        root.runCommand(["sync-theme"])
      } else {
        root.refresh()
      }
    }
  }

  Timer {
    id: rgbDebounce
    interval: 60
    repeat: false
    onTriggered: {
      var hex = root.rgbToHex(root.rVal, root.gVal, root.bVal)
      root.mode = "custom"
      root.rainbow = false
      root.activeHex = hex
      root.customHex = hex
      root.runCommand(["set-color", hex])
    }
  }

  Process {
    id: statusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatusJson(text)
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatusJson(text)
    }
    onExited: {
      if (root.pendingArgs) {
        var next = root.pendingArgs
        root.pendingArgs = null
        root.runCommand(next)
      }
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰌌"
    tooltipText: strings.t("title")
    active: root.opened
    onPressed: function(b) {
      if (b === Qt.RightButton) root.toggleThemeSync()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(340))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        // ---------- Hero: live color swatch + title + hex ----------
        Item {
          width: parent.width
          implicitHeight: Math.max(swatch.height, heroLabels.implicitHeight)

          BorderSurface {
            id: swatch
            width: Style.space(34)
            height: Style.space(34)
            radius: Style.cornerRadius
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            color: root.brightness > 0 ? root.previewColor : Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.12)
            borderSpec: Border.flat(root.bar.foreground, 1)

            Behavior on color { ColorAnimation { duration: Style.duration(150) } }
          }

          Column {
            id: heroLabels
            anchors.left: swatch.right
            anchors.leftMargin: Style.space(12)
            anchors.right: hexLabel.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              text: strings.t("title")
              textFormat: Text.PlainText
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              text: root.statusSubtitle()
              textFormat: Text.PlainText
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.1
              elide: Text.ElideRight
              width: parent.width
            }
          }

          Text {
            id: hexLabel
            text: root.activeHex.toUpperCase()
            textFormat: Text.PlainText
            color: root.bar.foreground
            opacity: 0.85
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        // ---------- Error / permission banner ----------
        BorderSurface {
          visible: !root.available || !root.writable
          width: parent.width
          implicitHeight: errText.implicitHeight + Style.space(14)
          radius: Style.cornerRadius
          color: Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.16)
          borderSpec: Border.flat(Commons.Color.urgent, 1)

          Text {
            id: errText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.space(8)
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            text: !root.available ? strings.t("error.unavailable") : strings.t("error.permissions")
          }
        }

        // ---------- Sync with Omarchy theme ----------
        Toggle {
          width: parent.width
          label: strings.t("sync.label")
          description: strings.t("sync.desc").arg(root.themeHex.toUpperCase())
          checked: root.syncTheme && !root.rainbow
          foreground: root.bar.foreground
          accent: Commons.Color.accent
          fontFamily: root.bar.fontFamily
          onClicked: root.toggleThemeSync()
        }

        PanelSeparator {
          foreground: root.bar.foreground
        }

        // ---------- Preset swatches ----------
        Column {
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: strings.t("section.presets")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          Grid {
            id: swatchGrid
            width: parent.width
            columns: 5
            columnSpacing: Style.space(8)
            rowSpacing: Style.space(8)

            readonly property real cellWidth: (width - columnSpacing * (columns - 1)) / columns

            Repeater {
              model: root.presetColors

              Item {
                required property string modelData
                width: swatchGrid.cellWidth
                height: Style.space(28)

                readonly property bool selected: !root.syncTheme && !root.rainbow && root.activeHex === modelData.toLowerCase()

                BorderSurface {
                  anchors.fill: parent
                  radius: Style.cornerRadius
                  color: modelData
                  borderSpec: selected
                    ? Border.flat(root.bar.foreground, 2)
                    : Border.flat(Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.25), 1)
                  scale: swatchMouse.pressed ? 0.94 : (swatchMouse.containsMouse ? 1.04 : 1.0)
                  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
                }

                MouseArea {
                  id: swatchMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.setCustomColor(modelData)
                }
              }
            }
          }
        }

        // ---------- Custom RGB sliders ----------
        Column {
          width: parent.width
          spacing: Style.space(6)

          PanelSectionHeader {
            text: strings.t("section.rgb")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          RgbChannelRow {
            width: parent.width
            label: strings.t("channel.r")
            channelColor: "#e05555"
            value: root.rVal
            onMovedValue: function(v) {
              root.rVal = Math.round(v)
              rgbDebounce.restart()
            }
          }

          RgbChannelRow {
            width: parent.width
            label: strings.t("channel.g")
            channelColor: "#55c878"
            value: root.gVal
            onMovedValue: function(v) {
              root.gVal = Math.round(v)
              rgbDebounce.restart()
            }
          }

          RgbChannelRow {
            width: parent.width
            label: strings.t("channel.b")
            channelColor: "#5588ee"
            value: root.bVal
            onMovedValue: function(v) {
              root.bVal = Math.round(v)
              rgbDebounce.restart()
            }
          }
        }

        PanelSeparator {
          foreground: root.bar.foreground
        }

        // ---------- Brightness ----------
        Column {
          width: parent.width
          spacing: Style.space(6)

          Row {
            width: parent.width
            PanelSectionHeader {
              text: strings.t("section.brightness")
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              width: parent.width - brightLabel.implicitWidth
            }
            Text {
              id: brightLabel
              text: Math.round((root.brightness / Math.max(1, root.maxBrightness)) * 100) + "%"
              textFormat: Text.PlainText
              color: root.bar.foreground
              opacity: 0.75
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }

          PanelSlider {
            width: parent.width
            bar: root.bar
            minimum: 0
            maximum: root.maxBrightness
            step: 1
            integer: true
            tickCount: root.maxBrightness + 1
            value: root.brightness
            onMoved: function(v) { root.setBrightnessLevel(v) }
          }
        }

        // ---------- Rainbow animation toggle ----------
        Toggle {
          visible: root.rainbowAvailable
          width: parent.width
          label: strings.t("rainbow.label")
          description: strings.t("rainbow.desc")
          checked: root.rainbow
          foreground: root.bar.foreground
          accent: Commons.Color.accent
          fontFamily: root.bar.fontFamily
          onClicked: root.toggleRainbow()
        }
      }
    }
  }

  component RgbChannelRow: Row {
    property string label: ""
    property color channelColor: "#ffffff"
    property int value: 0
    signal movedValue(real v)

    spacing: Style.space(8)

    Text {
      text: parent.label
      textFormat: Text.PlainText
      color: parent.channelColor
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: true
      width: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
    }

    PanelSlider {
      width: parent.width - Style.space(16) - Style.space(32) - parent.spacing * 2
      bar: root.bar
      minimum: 0
      maximum: 255
      step: 1
      integer: true
      value: parent.value
      fillColor: parent.channelColor
      knobColor: parent.channelColor
      onMoved: function(v) { parent.movedValue(v) }
    }

    Text {
      text: String(parent.value)
      textFormat: Text.PlainText
      color: root.bar.foreground
      opacity: 0.75
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.caption
      width: Style.space(32)
      horizontalAlignment: Text.AlignRight
      anchors.verticalCenter: parent.verticalCenter
    }
  }
}
