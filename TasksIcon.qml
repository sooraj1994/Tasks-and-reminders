import QtQuick
import QtQuick.Shapes

// The widget's mark: an alarm clock with a tick for hands. Drawn on a 16 by 16
// canvas, which the bar scales to the size of its other icons.
Item {
  id: root

  property color color: "white"

  implicitWidth: 16
  implicitHeight: 16

  Shape {
    anchors.fill: parent
    // Smooth at whatever size the bar scales it to.
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: root.color
      strokeWidth: 1.5
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin

      // Face, tick, then the two bells.
      PathSvg {
        path: "M 2.4 9.2 A 5.6 5.6 0 1 1 13.6 9.2 A 5.6 5.6 0 1 1 2.4 9.2 Z"
          + " M 5.6 9.3 L 7.4 11 L 10.5 7.4 M 1.4 4.2 L 4 1.9 M 14.6 4.2 L 12 1.9"
      }
    }
  }
}
