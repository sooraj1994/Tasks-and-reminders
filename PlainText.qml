import QtQuick
import qs.Commons
import qs.Commons as Commons

// Text in the panel's font that never reads its content as markup.
Text {
  textFormat: Text.PlainText
  color: Commons.Color.popups.text
  font.family: Style.font.family
  font.pixelSize: Style.font.body
}
