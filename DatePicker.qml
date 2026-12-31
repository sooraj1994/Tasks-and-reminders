import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Tasks.js" as Tasks

// A month to pick a start date from. Days are "2027-01-31" keys, which sort as
// text. The month on screen is always the one the cursor is in, and days that
// have gone by can't be picked.
Column {
  id: root

  property color foreground: Commons.Color.popups.text
  property string today: ""
  property string cursorKey: ""
  property string previousTip: ""
  property string nextTip: ""

  readonly property date cursorDate: Tasks.keyDate(cursorKey || "2000-01-01")
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  readonly property var days: Tasks.monthGrid(cursorKey || "2000-01-01", locale.firstDayOfWeek)
  readonly property real cellWidth: Math.floor(width / 7)

  signal picked(string key)
  signal cancelled()

  spacing: Style.space(4)

  function show(key) {
    today = Tasks.dateKey(new Date())
    cursorKey = key > today ? key : today
    forceActiveFocus()
  }

  function moveTo(key) { cursorKey = key > today ? key : today }

  Keys.onPressed: function(event) {
    var key = Util.readingKey(event, true)
    if (key === Qt.Key_Left) moveTo(Tasks.addDays(cursorKey, -1))
    else if (key === Qt.Key_Right) moveTo(Tasks.addDays(cursorKey, 1))
    else if (key === Qt.Key_Up || key === Qt.Key_K) moveTo(Tasks.addDays(cursorKey, -7))
    else if (key === Qt.Key_Down || key === Qt.Key_J) moveTo(Tasks.addDays(cursorKey, 7))
    else if (key === Qt.Key_PageUp) moveTo(Tasks.addMonths(cursorKey, -1))
    else if (key === Qt.Key_PageDown) moveTo(Tasks.addMonths(cursorKey, 1))
    else if (key === Qt.Key_Home || key === Qt.Key_T) moveTo(today)
    else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) picked(cursorKey)
    else if (key === Qt.Key_Escape || key === Qt.Key_Tab || key === Qt.Key_Backtab) cancelled()
    else return
    event.accepted = true
  }

  Item {
    width: parent.width
    height: next.implicitHeight

    PanelActionButton {
      id: previous
      anchors.left: parent.left
      enabled: root.cursorKey.slice(0, 7) > root.today.slice(0, 7)
      iconText: Commons.I18n.rightToLeft ? "󰅂" : "󰅁"
      tooltipText: root.previousTip
      foreground: root.foreground
      onClicked: root.moveTo(Tasks.addMonths(root.cursorKey, -1))
    }

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.locale.standaloneMonthName(root.cursorDate.getMonth(), Locale.LongFormat)
        + " " + root.cursorDate.toLocaleDateString(root.locale, "yyyy")
      color: root.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.bold: true
    }

    PanelActionButton {
      id: next
      anchors.right: parent.right
      iconText: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
      tooltipText: root.nextTip
      foreground: root.foreground
      onClicked: root.moveTo(Tasks.addMonths(root.cursorKey, 1))
    }
  }

  Row {
    Repeater {
      model: 7
      Text {
        required property int index
        width: root.cellWidth
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: root.locale.dayName((root.locale.firstDayOfWeek + index) % 7, Locale.ShortFormat)
        color: Qt.darker(root.foreground, 1.4)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }

  Grid {
    columns: 7

    Repeater {
      model: root.days

      CursorSurface {
        id: cell
        required property string modelData
        readonly property bool past: modelData < root.today
        readonly property bool otherMonth: modelData.slice(0, 7) !== root.cursorKey.slice(0, 7)

        width: root.cellWidth
        height: Style.space(28)
        foreground: root.foreground
        hasCursor: modelData === root.cursorKey || (mouse.containsMouse && !past)
        bordered: modelData === root.today

        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(Number(cell.modelData.slice(8)))
          color: root.foreground
          opacity: cell.past ? 0.3 : (cell.otherMonth ? 0.55 : 1)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: cell.modelData === root.today
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          enabled: !cell.past
          cursorShape: Qt.PointingHandCursor
          onClicked: root.picked(cell.modelData)
        }
      }
    }
  }
}
