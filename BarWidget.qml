import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Date/time label for the bar, and the host for the calendar popup.
//
// Left click reveals the calendar, asking "what is the date?" is what a
// click on a clock means. Right click walks the common label formats, and
// middle click opens the timezone picker.
BarWidget {
  id: root
  moduleName: "promaa.clock"

  property date displayDate: clock.date

  readonly property string configuredFormat: vertical
    ? setting("verticalFormat", "HH\n—\nmm")
    : setting("format", "dddd HH:mm")
  readonly property string configuredAltFormat: vertical
    ? setting("verticalFormatAlt", "dd\nMMM\n'W'ww\n''yy")
    : setting("formatAlt", "d MMMM 'W'ww yyyy")
  readonly property int clockHourCycle: Model.normalizedHourCycle(setting(
    "clockHourCycle",
    Model.hourCycleForClockFormat(configuredFormat, 24)
  ))

  readonly property var formatRing: Model.clockFormatRing(configuredFormat, configuredAltFormat, Model.clockFormats(vertical))

  // What the bar shows is what shell.json stores, so a cycled format is the
  // format from then on rather than something that reverts on restart.
  readonly property string activeFormat: Model.clockFormatForHourCycle(configuredFormat, clockHourCycle)
  readonly property string displayText: formatted(displayDate)
  readonly property var verticalLines: displayText.split("\n")
  readonly property bool showNextEventInBar: Boolean(setting("showNextEventInBar", false))
  readonly property string nextEventBarPosition: Model.normalizedBarEventPosition(setting("nextEventBarPosition", "right"))
  readonly property var nextBarEvent: panelLoader.item ? panelLoader.item.nextBarEvent : null
  readonly property string todayKey: Model.keyForDate(displayDate)
  readonly property string nextEventBarText: showNextEventInBar
    ? Model.formatBarNextEvent(nextBarEvent, todayKey, clockHourCycle, 24)
    : ""
  readonly property string nextEventTooltip: showNextEventInBar
    ? Model.formatBarNextEventTooltip(nextBarEvent, todayKey, clockHourCycle)
    : ""
  readonly property color nextEventColor: (nextBarEvent && nextBarEvent.color) ? nextBarEvent.color : Color.accent
  readonly property bool showingNextEvent: !vertical && showNextEventInBar && nextEventBarText !== ""

  function refresh() {
    displayDate = new Date()
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }

  function cycleFormat() {
    var current = String(configuredFormat)
    var next = Model.nextClockFormat(formatRing, current)
    if (next === "" || next === current) return

    var entry = { id: root.moduleName }
    for (var key in root.settings) if (key !== "id") entry[key] = root.settings[key]
    entry[vertical ? "verticalFormat" : "format"] = next
    entry.clockHourCycle = Model.hourCycleForClockFormat(next, root.clockHourCycle)

    // Applied locally first so the label changes on the click itself; the
    // shell.json write comes back through the bar as the same value.
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function formatted(date) {
    return Qt.formatDateTime(date, activeFormat.replace(/ww/g, Model.isoWeekLiteral(date.getFullYear(), date.getMonth(), date.getDate())))
  }

  // ---- Calendar popup. Shape contract for shell.summon/hide/toggle
  //      routing: Bar.findPanelWidget requires open/close/opened on the
  //      bar-widget root.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() {
    if (panelLoader.item) panelLoader.item.open()
  }

  function close() {
    if (panelLoader.item) panelLoader.item.close()
  }

  function togglePanel() {
    if (panelLoader.item) panelLoader.item.toggle()
  }

  function quickAdd(text) {
    if (panelLoader.item) panelLoader.item.quickAdd(text)
  }

  function toggleWeekStart() {
    if (panelLoader.item) panelLoader.item.toggleWeekStart()
  }

  // The clock fills more slot than it paints a mark for, at both
  // orientations: horizontally it is a text label in a padded slot, so the
  // dot takes the label width; vertically it is a stack of icon-sized lines,
  // so the dot takes one line, the same mark every icon widget gets, rather
  // than a rule running the height of the whole stack.
  readonly property real openPanelIndicatorWidth: showingNextEvent ? horizontalRow.implicitWidth : button.labelWidth
  readonly property real openPanelIndicatorHeight: Math.max(Style.space(10), Math.round(Style.bar.iconSlot * 0.55))

  // Forwarded so this widget can stand in for the panel as the bar's popout
  // identity: Bar.requestPopout prefers closeForPopoutSwitch over close, and
  // KeyboardPanel reads popoutSwitchClosing back off its owner.
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
    onDateChanged: root.displayDate = date
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  IpcHandler {
    target: "promaa.clock"

    function refresh(): void { root.broadcast("refresh") }
    function cycleFormat(): void { root.cycleFormat() }
    function toggleWeekStart(): void { root.toggleWeekStart() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
    function addEvent(): void { root.quickAdd("") }
    function quickAdd(text: string): void { root.quickAdd(text) }
    function nextEvent(): string { return panelLoader.item ? panelLoader.item.nextEventSummary() : "" }
  }

  IpcHandler {
    target: "omarchy.clock"

    function refresh(): void { root.broadcast("refresh") }
    function cycleFormat(): void { root.cycleFormat() }
    function toggleWeekStart(): void { root.toggleWeekStart() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
    function addEvent(): void { root.quickAdd("") }
    function quickAdd(text: string): void { root.quickAdd(text) }
    function nextEvent(): string { return panelLoader.item ? panelLoader.item.nextEventSummary() : "" }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vertical ? "" : root.displayText
    tooltipText: root.nextEventTooltip
    labelVisible: !root.vertical && !root.showingNextEvent
    hasVisualContent: root.vertical ? root.verticalLines.length > 0 : text !== ""
    fixedWidth: root.showingNextEvent ? Math.max(12, horizontalRow.implicitWidth + button.scaledHorizontalMargin * 2) : -1
    fixedHeight: root.vertical ? root.verticalLines.length * Style.bar.iconSlot : -1
    horizontalMargin: 8.75
    verticalPadding: 8.75

    onPressed: function(b) {
      if (b === Qt.RightButton) root.cycleFormat()
      else if (b === Qt.MiddleButton) { if (root.bar) root.bar.run("omarchy-menu-timezone") }
      else root.togglePanel()
    }

    FontMetrics {
      id: barFontMetrics
      font.family: button.fontFamily
      font.pixelSize: button.fontSize
    }

    Row {
      id: horizontalRow
      visible: root.showingNextEvent
      anchors.centerIn: parent
      spacing: Style.space(6)
      scale: button.pressScale
      readonly property real textVerticalOffset: (barFontMetrics.descent - barFontMetrics.ascent + barFontMetrics.tightBoundingRect("0").height) / 2
      readonly property bool eventOnLeft: root.nextEventBarPosition === "left"

      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: horizontalRow.textVerticalOffset
        text: horizontalRow.eventOnLeft ? root.nextEventBarText : root.displayText
        color: button.foreground
        opacity: horizontalRow.eventOnLeft ? 0.85 : 1.0
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
        renderType: Text.NativeRendering
      }

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(5)
        height: Style.space(5)
        radius: width / 2
        color: root.nextEventColor
      }

      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: horizontalRow.textVerticalOffset
        text: horizontalRow.eventOnLeft ? root.displayText : root.nextEventBarText
        color: button.foreground
        opacity: horizontalRow.eventOnLeft ? 1.0 : 0.85
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
        renderType: Text.NativeRendering
      }
    }

    Column {
      visible: root.vertical
      anchors.fill: parent

      Repeater {
        model: root.verticalLines

        OpticalGlyph {
          required property string modelData
          width: button.width
          height: Style.bar.iconSlot
          text: modelData
          fontFamily: button.fontFamily
          fontSize: modelData.length > 3
            ? button.fontSize * 0.9
            : button.fontSize
          color: button.foreground
        }
      }
    }
  }
}
