import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Tasks.js" as Tasks

// To-do list: the bar shows how many tasks are open, a click opens the list.
// Tasks live in a plain JSON file, which is watched, so the copy of this
// widget on every monitor stays in step.
BarWidget {
  id: root
  moduleName: "dragowan.tasks"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property string dataDir: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/dragowan.tasks"
  property bool dirReady: false
  // Nothing is written until the file has been read, so a file that can't be
  // read is never replaced by an empty list.
  property bool loaded: false
  property string errorKey: ""

  property var tasks: []
  // The file's contents that `tasks` stands for.
  property string fileText: ""
  readonly property int openTasks: Tasks.openCount(tasks)
  property int cursor: -1
  // Where a selection of several tasks began; it runs from here to the
  // cursor. -1 when there is none, which any other move or change brings back.
  property int anchor: -1
  property bool extending: false
  onCursorChanged: if (!extending) anchor = -1
  // The task the form is changing, or 0 when it adds a new one.
  property int editingId: 0

  // ---- Panel contract the bar uses to open, close and switch panels.
  property bool opened: false
  property bool popoutSwitchClosing: false
  function open() {
    if (opened) return
    // Completed tasks stay in view until the list is next opened, so one
    // ticked by mistake can still be unticked.
    if (openTasks < tasks.length) commit(Tasks.clearDone(tasks))
    cursor = -1
    opened = true
  }
  function close() {
    opened = false
    if (!panel.loadedContent) return
    panel.loadedContent.calendarOpen = false
    if (editingId) panel.loadedContent.resetForm()
  }
  function toggle() { opened ? close() : open() }
  function closeForPopoutSwitch() {
    popoutSwitchClosing = true
    close()
    Qt.callLater(function() { popoutSwitchClosing = false })
  }

  function commit(next) {
    if (!loaded || !next) return false
    tasks = next
    cursor = Math.min(cursor, next.length - 1)
    fileText = Tasks.serialize(next)
    file.setText(fileText)
    return true
  }

  function load(contents) {
    // Our own save comes back through the watcher; leave the list alone then.
    var parsed = contents === fileText ? tasks : Tasks.parse(contents)
    loaded = parsed !== null
    errorKey = loaded ? "" : "loadError"
    if (!loaded || parsed === tasks) return
    fileText = contents
    tasks = parsed
    cursor = Math.min(cursor, parsed.length - 1)
  }

  readonly property var dateLocale: Qt.locale(Commons.I18n.formatLocale)

  function formatStart(start) {
    return new Date(Tasks.startMs(start)).toLocaleString(dateLocale, "ddd d MMM yyyy, HH:mm")
  }

  function notify(title, body) {
    // Arguments, never a shell line. The word joiner keeps a task named like
    // an option ("--exec") from being read as one.
    Quickshell.execDetached(["omarchy-notification-send", "-g", "󰂞", "-u", "normal", "--sticky", title,
      body.replace(/^-/, "\u2060-"), "--exec", "omarchy-shell", "dragowan.tasks", "open"])
  }

  function isSelected(index) {
    return anchor !== -1 && index >= Math.min(anchor, cursor) && index <= Math.max(anchor, cursor)
  }

  // The selected tasks as lines of text, or the one under the cursor.
  function copyTasks() {
    var text = tasks.filter(function(task, i) { return i === cursor || isSelected(i) })
      .map(function(task) { return task.text }).join("\n")
    if (text !== "") Quickshell.execDetached(["wl-copy", "--", text])
  }

  function remind() {
    var due = Tasks.due(tasks, Date.now())
    if (due.length === 0 || !commit(Tasks.markReminded(tasks, due))) return
    // After a weekend away, one card rather than a stack of them.
    if (due.length > 3) {
      notify(strings.t("reminderTitle"), strings.tn("reminderMany", due.length).arg(Commons.I18n.formatNumber(due.length)))
      return
    }
    due.forEach(function(task) { notify(strings.t("reminderTitle"), task.text) })
  }

  // Runs only while a task is waiting to start, and only in the copy of the
  // widget that owns the IPC target, so several monitors send one reminder.
  Timer {
    id: reminderTimer
    readonly property bool wanted: ipc.enabled && root.loaded && Tasks.waiting(root.tasks).length > 0
    function arm() {
      stop()
      if (!wanted) return
      interval = Tasks.nextCheck(root.tasks, Date.now())
      start()
    }
    onWantedChanged: arm()
    onTriggered: { root.remind(); arm() }
  }
  onTasksChanged: {
    anchor = -1
    reminderTimer.arm()
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    running: true
    command: ["bash", "-c", "umask 077; mkdir -p -- \"$1\" && { [[ -e $1/tasks.json ]] || echo '[]' >\"$1/tasks.json\"; }", "tasks", root.dataDir]
    onExited: function(code) {
      if (code === 0) root.dirReady = true
      else root.errorKey = "loadError"
    }
  }

  FileView {
    id: file
    path: root.dirReady ? root.dataDir + "/tasks.json" : ""
    atomicWrites: true
    blockWrites: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: if (root.dirReady) root.load(text())
    onLoadFailed: if (root.dirReady) { root.loaded = false; root.errorKey = "loadError" }
    onSaved: root.errorKey = ""
    onSaveFailed: root.errorKey = "saveError"
  }

  ShellIpc {
    id: ipc
    target: "dragowan.tasks"
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    iconComponent: Component {
      TasksIcon { color: button.active ? button.activeColor : button.foreground }
    }
    labelText: root.openTasks > 0 && !root.vertical ? Commons.I18n.formatNumber(root.openTasks) : ""
    active: root.errorKey !== ""
    tooltipText: root.errorKey !== "" ? strings.t(root.errorKey)
      : root.openTasks > 0
        ? strings.tn("open", root.openTasks).arg(Commons.I18n.formatNumber(root.openTasks))
        : strings.t("allDone")
    onPressed: root.toggle()
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent ? panel.loadedContent.input : null
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keys
      property alias input: input
      readonly property color foreground: Commons.Color.popups.text

      anchors.fill: parent
      implicitHeight: column.implicitHeight
      blocked: input.activeFocus || dateInput.activeFocus || timeInput.activeFocus || (calendar.item !== null && calendar.item.activeFocus)

      // The calendar takes the list's place while a date is being picked.
      property bool calendarOpen: false

      // Puts back what a field held when an edit isn't allowed, keeping the
      // text cursor where it was.
      function filterEdit(field, wanted) {
        if (wanted !== field.text) {
          var fromEnd = field.text.length - field.cursorPosition
          field.text = wanted
          field.cursorPosition = Math.max(0, wanted.length - fromEnd)
        }
        field.previousText = field.text
      }

      // 24:00 is 00:00 on the day after.
      function rollMidnight() {
        var date = Tasks.dayAfter(dateInput.text, new Date())
        if (!date) return
        dateInput.text = date
        timeInput.text = "00:00"
      }

      function openCalendar() {
        calendar.active = true
        calendarOpen = true
        calendar.item.show(Tasks.parseDate(dateInput.text, new Date()) || "")
      }

      function closeCalendar(next) {
        calendarOpen = false
        next.forceActiveFocus()
      }

      readonly property var when: Tasks.resolve(dateInput.text, timeInput.text, new Date())

      function resetForm() {
        root.editingId = 0
        calendarOpen = false
        input.clear()
        dateInput.clear()
        timeInput.clear()
      }

      function editTask(task) {
        root.editingId = task.id
        input.text = task.text
        dateInput.text = task.start.slice(0, 10)
        timeInput.text = task.start.slice(11)
        focusInput()
      }

      function submit() {
        var when = Tasks.resolve(dateInput.text, timeInput.text, new Date())
        var edited = root.tasks.find(function(t) { return t.id === root.editingId })
        // Rewording a task that has already started keeps its start.
        if (when.error !== "" && !(when.error === "past" && edited && edited.start === when.start)) {
          (when.error === "badTime" ? timeInput : dateInput).forceActiveFocus()
          return
        }
        var next = edited ? Tasks.edit(root.tasks, edited.id, input.text, when.start)
          : Tasks.add(root.tasks, input.text, when.start)
        if (!root.commit(next)) { input.forceActiveFocus(); return }
        resetForm()
        focusInput()
        if (!edited) list.positionViewAtBeginning()
      }

      // Ctrl+Shift+Up/Down selects to the start or end of a field. Left and
      // Right select by word without any help.
      function selectKey(event, field) {
        var both = Qt.ControlModifier | Qt.ShiftModifier
        if ((event.modifiers & both) !== both || (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down)) return false
        field.moveCursorSelection(event.key === Qt.Key_Up ? 0 : field.text.length)
        event.accepted = true
        return true
      }

      function formKey(event, field, previous, next) {
        if (selectKey(event, field)) return
        if (event.key === Qt.Key_Escape) {
          if (root.editingId) { resetForm(); focusInput() } else root.close()
        } else if (event.key === Qt.Key_Tab) {
          next.forceActiveFocus()
        } else if (event.key === Qt.Key_Backtab) {
          previous.forceActiveFocus()
        } else if (event.key === Qt.Key_Down && root.tasks.length > 0) {
          calendarOpen = false
          keys.forceActiveFocus()
          moveCursor(1)
        } else return
        event.accepted = true
      }

      function focusInput() {
        root.cursor = -1
        input.forceActiveFocus()
      }

      function extendSelection(step) {
        root.extending = true
        if (root.anchor === -1) root.anchor = root.cursor
        root.cursor = Math.max(0, Math.min(root.cursor + step, root.tasks.length - 1))
        root.extending = false
        list.positionViewAtIndex(root.cursor, ListView.Contain)
      }

      function moveCursor(step) {
        root.anchor = -1
        var next = root.cursor + step
        if (next < 0) { focusInput(); return }
        root.cursor = Math.min(next, root.tasks.length - 1)
        list.positionViewAtIndex(root.cursor, ListView.Contain)
      }

      onMoveRequested: function(dx, dy) { if (dy !== 0) moveCursor(dy) }
      // Ctrl+Up/Down arrives here; with Shift it selects tasks.
      reorderable: true
      onReorderRequested: function(dy) { shiftHeld ? extendSelection(dy) : moveCursor(dy) }
      onActivateRequested: {
        var task = root.tasks[root.cursor]
        if (task) root.commit(Tasks.toggle(root.tasks, task.id))
      }
      onDeleteRequested: {
        var task = root.tasks[root.cursor]
        if (task) root.commit(Tasks.remove(root.tasks, task.id))
        if (root.tasks.length === 0) focusInput()
      }
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        if (root.bar && typeof root.bar.switchPanelFrom === "function") root.bar.switchPanelFrom(root, direction)
      }
      onTextKey: function(text, modifiers) {
        if (modifiers & Qt.ControlModifier) {
          if (text === "\u0003") root.copyTasks()
        } else if (text === "a" || text === "n") focusInput()
        else if (text === "e" && root.tasks[root.cursor]) editTask(root.tasks[root.cursor])
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(10)

        Item {
          width: parent.width
          height: Math.max(title.implicitHeight, clearButton.implicitHeight)

          PlainText {
            id: title
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: strings.t("title")
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          PanelActionButton {
            id: clearButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.openTasks < root.tasks.length
            iconText: "󰩺"
            tooltipText: strings.t("clearDone")
            foreground: keys.foreground
            onClicked: root.commit(Tasks.clearDone(root.tasks))
          }
        }

        TextField {
          id: input
          width: parent.width
          enabled: root.loaded
          foreground: keys.foreground
          placeholderText: strings.t(root.editingId ? "editing" : "add")
          maximumLength: Tasks.maxLength
          onAccepted: keys.submit()
          onActiveFocusChanged: if (activeFocus) root.cursor = -1
          Keys.onPressed: function(event) { keys.formKey(event, input, timeInput, dateInput) }
        }

        Row {
          id: whenRow
          width: parent.width
          spacing: Style.space(8)

          TextField {
            id: dateInput
            width: whenRow.width - timeInput.width - whenRow.spacing
            enabled: root.loaded
            foreground: keys.foreground
            placeholderText: strings.t("date")
            maximumLength: 20
            property string previousText: ""
            onTextEdited: keys.filterEdit(dateInput, Tasks.editedDate(text, previousText))
            onTextChanged: Qt.callLater(function() { dateInput.previousText = dateInput.text })
            trailingPadding: calendarButton.width + Style.space(6)
            onAccepted: keys.submit()
            onActiveFocusChanged: if (activeFocus) root.cursor = -1
            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Down && !(event.modifiers & Qt.ShiftModifier)) {
                keys.openCalendar()
                event.accepted = true
              } else keys.formKey(event, dateInput, input, timeInput)
            }

            PanelActionButton {
              id: calendarButton
              anchors.right: parent.right
              anchors.rightMargin: Style.space(4)
              anchors.verticalCenter: parent.verticalCenter
              iconText: "󰸘"
              tooltipText: strings.t("calendar")
              foreground: keys.foreground
              onClicked: keys.calendarOpen ? keys.closeCalendar(dateInput) : keys.openCalendar()
            }
          }

          TextField {
            id: timeInput
            width: Math.round(whenRow.width * 0.3)
            enabled: root.loaded
            foreground: keys.foreground
            placeholderText: strings.t("time")
            maximumLength: 10
            property string previousText: ""
            onTextEdited: {
              keys.filterEdit(timeInput, Tasks.editedTime(text, previousText))
              if (/^24[:.]00$/.test(text)) keys.rollMidnight()
            }
            onTextChanged: Qt.callLater(function() { timeInput.previousText = timeInput.text })
            onAccepted: keys.submit()
            onActiveFocusChanged: {
              if (activeFocus) root.cursor = -1
              else if (text === "24") keys.rollMidnight()
            }
            Keys.onPressed: function(event) { keys.formKey(event, timeInput, dateInput, input) }
          }
        }

        PlainText {
          width: parent.width
          visible: text !== ""
          text: keys.when.error !== "" ? strings.t(keys.when.error)
            : keys.when.start !== "" ? strings.t("willRemind").arg(root.formatStart(keys.when.start)) : ""
          color: keys.when.error !== "" ? Commons.Color.urgent : Qt.darker(keys.foreground, 1.4)
          wrapMode: Text.WordWrap
          font.pixelSize: Style.font.bodySmall
        }

        // Built the first time it is opened.
        Loader {
          id: calendar
          width: parent.width
          active: false
          visible: keys.calendarOpen
          sourceComponent: DatePicker {
            foreground: keys.foreground
            previousTip: strings.t("previousMonth")
            nextTip: strings.t("nextMonth")
            onPicked: function(key) {
              dateInput.text = key
              keys.closeCalendar(timeInput)
            }
            onCancelled: keys.closeCalendar(dateInput)
          }
        }

        PlainText {
          width: parent.width
          visible: root.errorKey !== "" || (root.tasks.length === 0 && !keys.calendarOpen)
          text: strings.t(root.errorKey || "empty")
          color: root.errorKey !== "" ? Commons.Color.urgent : Qt.darker(keys.foreground, 1.4)
          wrapMode: Text.WordWrap
        }

        ListView {
          id: list
          width: parent.width
          height: Math.min(contentHeight, Style.space(400))
          visible: root.tasks.length > 0 && !keys.calendarOpen
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          // Changes only the rows that differ, so the list keeps its scroll position.
          model: ScriptModel { values: root.tasks }

          delegate: CursorSurface {
            id: row
            required property var modelData
            required property int index

            width: ListView.view.width
            height: Math.max(details.implicitHeight, remove.implicitHeight) + Style.space(8)
            foreground: keys.foreground
            hasCursor: root.cursor === index
            current: root.isSelected(index)

            function takeCursor() {
              if (root.cursor === index) return
              keys.forceActiveFocus()
              root.cursor = index
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              // Only real movement takes the cursor, not rows sliding
              // under a pointer that is standing still.
              onPositionChanged: row.takeCursor()
              onClicked: root.commit(Tasks.toggle(root.tasks, row.modelData.id))
            }

            PlainText {
              id: check
              anchors.left: parent.left
              anchors.leftMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              text: row.modelData.done ? "󰄲" : "󰄱"
              color: row.modelData.done ? Qt.darker(keys.foreground, 1.6) : keys.foreground
              font.pixelSize: Style.font.icon
            }

            Column {
              id: details
              anchors.left: check.right
              anchors.right: editButton.left
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter

              PlainText {
                width: parent.width
                text: row.modelData.text
                color: check.color
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                font.strikeout: row.modelData.done
              }

              PlainText {
                width: parent.width
                visible: row.modelData.start !== ""
                text: visible ? (row.modelData.reminded ? "󰂞 " : "󰂜 ") + root.formatStart(row.modelData.start) : ""
                color: row.modelData.reminded && !row.modelData.done
                  ? Commons.Color.accent : Qt.darker(keys.foreground, 1.4)
                elide: Text.ElideRight
                font.pixelSize: Style.font.bodySmall
              }
            }

            PanelActionButton {
              id: editButton
              anchors.right: remove.left
              anchors.verticalCenter: parent.verticalCenter
              opacity: row.hasCursor ? 1 : 0
              iconText: "󰏫"
              tooltipText: strings.t("edit")
              foreground: keys.foreground
              // Shown as soon as the pointer is on it, even if it skipped the row.
              onHovered: function(isHovered) { if (isHovered) row.takeCursor() }
              onClicked: keys.editTask(row.modelData)
            }

            PanelActionButton {
              id: remove
              anchors.right: parent.right
              anchors.rightMargin: Style.space(4)
              anchors.verticalCenter: parent.verticalCenter
              opacity: row.hasCursor ? 1 : 0
              iconText: "󰅖"
              tooltipText: strings.t("delete")
              foreground: keys.foreground
              hoverColor: Commons.Color.urgent
              onHovered: function(isHovered) { if (isHovered) row.takeCursor() }
              onClicked: root.commit(Tasks.remove(root.tasks, row.modelData.id))
            }
          }
        }
      }
    }
  }
}
