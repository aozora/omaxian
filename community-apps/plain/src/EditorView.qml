import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

// The text, its line numbers and its scrollbars. The TextArea's document is
// the one Document and Editing work on; nothing here ever sets its text.
Item {
    id: view

    property int fontSize: 12
    property bool wrap: false
    readonly property alias area: area
    readonly property int currentLine: editing.lineOf(area.cursorPosition)

    // The first and last line numbers on screen, so the gutter draws only
    // those however long the file is.
    property int firstLine: 1
    property int lastLine: 1

    function focusText() { area.forceActiveFocus() }

    function goToLine(line) {
        area.cursorPosition = editing.positionOfLine(line)
        focusText()
    }

    function toggleComment() { editing.toggleComment(area.selectionStart, area.selectionEnd) }

    function select(start, end) { area.select(start, end) }

    // Where paging left the cursor, and the column it pages in: kept across
    // Page Up and Down, so a short line on the way doesn't lose it, and
    // forgotten once the cursor moves some other way.
    property int pagedTo: -1
    property real pageX: 0

    // A screenful down (1) or up (-1) in whole lines, less one to keep its
    // place: the view scrolls by it and the cursor moves by it, so the
    // cursor stays where it was on screen; past the first or last
    // screenful, it goes to the start or end.
    function page(direction, extend) {
        const cursor = area.cursorRectangle
        if (area.cursorPosition !== pagedTo)
            pageX = cursor.x
        const lineHeight = Math.max(1, cursor.height)
        const step = Math.max(1, Math.floor(flick.height / lineHeight) - 1) * lineHeight
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + direction * step))
        const y = cursor.y + cursor.height / 2 + direction * step
        const position = y < 0 ? 0 : y > area.height ? area.length : area.positionAt(pageX, y)
        if (extend)
            area.moveCursorSelection(position, TextEdit.SelectCharacters)
        else
            area.cursorPosition = position
        pagedTo = area.cursorPosition
    }

    function updateVisibleLines() {
        firstLine = editing.lineOf(area.positionAt(0, flick.contentY))
        lastLine = editing.lineOf(area.positionAt(0, flick.contentY + flick.height))
    }

    // On a resize, a caret that was in view stays in view, scrolled to as
    // little as it takes, and a view scrolled away from it keeps its top
    // line. By the time the Flickable reports a new size, the text has been
    // laid out again and Qt has pulled the view to the caret, so the place is
    // remembered as it changes, and only at the size it was last kept at.
    property int topPosition: 0
    property real topOffset: 0
    property bool caretInWidth: true
    property bool caretInHeight: true
    property size placeSize

    function rememberPlace() {
        if (flick.width !== placeSize.width || flick.height !== placeSize.height)
            return
        const caret = area.cursorRectangle
        topPosition = area.positionAt(0, flick.contentY)
        topOffset = flick.contentY - area.positionToRectangle(topPosition).y
        caretInWidth = caret.x >= flick.contentX && caret.x + caret.width <= flick.contentX + flick.width
        caretInHeight = caret.y >= flick.contentY && caret.y + caret.height <= flick.contentY + flick.height
    }

    // Scrolls only when the place moved, so a resize doesn't stop a flick.
    function keepPlace() {
        const caret = area.cursorRectangle
        if (caretInWidth && caret.x + caret.width > flick.contentX + flick.width)
            flick.contentX = Math.min(flick.contentWidth - flick.width, caret.x + caret.width + area.rightPadding - flick.width)
        if (caretInHeight && caret.y + caret.height > flick.contentY + flick.height)
            flick.contentY = Math.min(flick.contentHeight - flick.height, caret.y + caret.height + area.bottomPadding - flick.height)
        else if (!caretInHeight && area.positionAt(0, flick.contentY) !== topPosition)
            flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, area.positionToRectangle(topPosition).y + topOffset))
        placeSize = Qt.size(flick.width, flick.height)
        rememberPlace()
    }

    FontMetrics {
        id: metrics
        font: area.font
    }

    Connections {
        target: doc
        // A reload from disk keeps the cursor on the same line.
        property int line: 1
        function onAboutToReload() { line = editing.lineOf(area.cursorPosition) }
        function onReloaded() { area.cursorPosition = editing.positionOfLine(line) }
        function onFileChanged() {
            // Qt's TextEdit puts the cursor at the end as it turns editable,
            // as a file it refused to open opens anyway: it stays put instead.
            if (area.readOnly === doc.editable) {
                const position = area.cursorPosition
                area.readOnly = !doc.editable
                area.cursorPosition = position
            }
            view.updateVisibleLines()
        }
    }

    Rectangle {
        id: gutter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        // Reading area.length re-evaluates this as the text changes, so the
        // width follows the number of digits in the line count.
        width: { area.length; return Math.max(3, String(editing.lineCount()).length) * metrics.averageCharacterWidth + 28 }
        color: theme.background
        clip: true

        // As many numbers as lines could fit on screen, which changes only
        // with the window's height or the text size. Following the lines
        // actually shown instead rebuilt every number on most scroll steps
        // with wrap on, where that count changes as long lines pass.
        Repeater {
            objectName: "lineNumbers"
            model: Math.ceil(flick.height / Math.max(1, metrics.height)) + 2
            delegate: Text {
                required property int index
                readonly property int line: view.firstLine + index
                visible: line <= view.lastLine
                // Re-read when anything moves the lines.
                y: { if (!visible) return 0; flick.contentY; area.contentHeight; area.width; return area.positionToRectangle(editing.positionOfLine(line)).y - flick.contentY }
                anchors.right: parent.right
                anchors.rightMargin: 14
                text: line
                font: area.font
                color: line === view.currentLine ? theme.foreground : theme.secondaryForeground
                opacity: line === view.currentLine ? 1 : 0.6
            }
        }
    }

    Flickable {
        id: flick
        objectName: "editorFlick"
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: gutter.right
        anchors.right: parent.right
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Wrapping text is as wide as the view. Following the text's own
        // width instead would keep it at the longest unwrapped line after
        // wrap was turned off and on again, so it never wrapped again.
        contentWidth: view.wrap ? width : area.implicitWidth
        contentHeight: area.implicitHeight
        onContentYChanged: {
            view.updateVisibleLines()
            view.rememberPlace()
        }
        onContentXChanged: view.rememberPlace()
        onWidthChanged: view.keepPlace()
        onHeightChanged: {
            view.updateVisibleLines()
            view.keepPlace()
        }

        // Shown whenever there's more to scroll to, not only while scrolling.
        ScrollBar.vertical: ThinScrollBar { ratio: flick.visibleArea.heightRatio }
        ScrollBar.horizontal: ThinScrollBar { ratio: flick.visibleArea.widthRatio }

        TextArea.flickable: TextArea {
            id: area
            textFormat: TextEdit.PlainText
            wrapMode: view.wrap ? TextEdit.Wrap : TextEdit.NoWrap
            // readOnly follows doc.editable through onFileChanged above.
            persistentSelection: true
            selectByMouse: true
            font.family: "monospace"
            font.pixelSize: view.fontSize
            color: theme.foreground
            selectionColor: win.tint(theme.accent, 0.35)
            selectedTextColor: theme.brightForeground
            tabStopDistance: metrics.averageCharacterWidth * 4
            leftPadding: 4
            rightPadding: 24
            topPadding: 16
            bottomPadding: 8
            background: Rectangle { color: theme.background }

            // The current line, faintly. A child of the text (beneath it)
            // rather than of the background, which TextArea.flickable places
            // outside the text's coordinates, so it would sit off by the padding.
            Rectangle {
                z: -1
                x: 0
                width: Math.max(area.width, flick.width) - 16
                y: area.cursorRectangle.y
                height: area.cursorRectangle.height
                color: win.tint(theme.foreground, 0.05)
                visible: area.selectionStart === area.selectionEnd
            }
            onCursorRectangleChanged: view.rememberPlace()
            onContentHeightChanged: view.updateVisibleLines()
            onWidthChanged: view.updateVisibleLines()

            // Keys the editor handles itself. Left alone while an input
            // method is composing, so it can use Enter, Tab and Escape.
            Keys.onPressed: function(event) {
                if (area.inputMethodComposing)
                    return
                // Page Up/Down, which TextEdit leaves alone: a screenful,
                // keeping the cursor at the same place on screen, and
                // selecting with Shift. Read-only files page too.
                if ((event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
                        && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                    view.page(event.key === Qt.Key_PageDown ? 1 : -1, event.modifiers & Qt.ShiftModifier)
                    event.accepted = true
                    return
                }
                if (area.readOnly)
                    return
                const plain = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && plain) {
                    // Shift+Enter too: a TextEdit would insert U+2028 there,
                    // which isn't a line break in a file.
                    area.cursorPosition = editing.newline(area.selectionStart, area.selectionEnd)
                    event.accepted = true
                } else if (event.key === Qt.Key_Tab && plain) {
                    // Across lines Tab indents them; within one it types the
                    // indentation over any selection, like any other key.
                    if (editing.lineOf(area.selectionStart) !== editing.lineOf(area.selectionEnd))
                        editing.indent(area.selectionStart, area.selectionEnd)
                    else
                        area.cursorPosition = editing.replace(area.selectionStart, area.selectionEnd, doc.indentUnit)
                    event.accepted = true
                } else if (event.key === Qt.Key_Backtab && plain) {
                    editing.outdent(area.selectionStart, area.selectionEnd)
                    event.accepted = true
                }
            }
            Keys.onEscapePressed: function(event) {
                if (findBar.visible)
                    findBar.hide()
                else if (doc.problem !== "None")
                    doc.dismissProblem()
                else
                    event.accepted = false
            }
        }
    }
}
