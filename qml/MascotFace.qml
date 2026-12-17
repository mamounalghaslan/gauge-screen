import QtQuick
import QtQuick.Shapes

// Draws a pose from mascot.js: two eyes and a mouth, nothing else.
Item {
    id: face

    property var pose
    property color tint
    property real blink: 0 // 0 open to 1 shut
    property real phase: 0 // moves the waves of a wobbly mouth

    component Eye: Shape {
        id: eye

        property real halfWidth
        property real upper
        property real lower

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: face.tint
            fillColor: face.tint
            strokeWidth: 18
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            startX: -eye.halfWidth
            startY: 0

            PathCubic {
                x: eye.halfWidth; y: 0
                control1X: -eye.halfWidth; control1Y: -eye.upper * 4 / 3
                control2X: eye.halfWidth; control2Y: -eye.upper * 4 / 3
            }
            PathCubic {
                x: -eye.halfWidth; y: 0
                control1X: eye.halfWidth; control1Y: eye.lower * 4 / 3
                control2X: -eye.halfWidth; control2Y: eye.lower * 4 / 3
            }
        }
    }

    Item {
        x: face.width / 2 + face.pose.bodyX
        y: face.height / 2 + face.pose.bodyY
        rotation: face.pose.roll
        scale: face.pose.size * 1.5 // poses are drawn small; this fills the screen

        Eye {
            x: -150 + face.pose.gazeX
            y: -70 + face.pose.gazeY
            rotation: face.pose.leftTilt
            halfWidth: face.pose.eyeWidth
            upper: face.pose.leftTop * (1 - face.blink)
            lower: face.pose.leftBottom * (1 - face.blink)
        }
        Eye {
            x: 150 + face.pose.gazeX
            y: -70 + face.pose.gazeY
            rotation: -face.pose.rightTilt
            halfWidth: face.pose.eyeWidth
            upper: face.pose.rightTop * (1 - face.blink)
            lower: face.pose.rightBottom * (1 - face.blink)
        }

        Shape {
            x: face.pose.mouthX + face.pose.gazeX * 0.4
            y: 92 + face.pose.gazeY * 0.4
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: face.tint
                fillColor: face.tint
                strokeWidth: 18
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap

                PathPolyline {
                    // Along the upper edge and back along the lower one. The two
                    // edges share a curve (smile or frown) and open like an ellipse.
                    path: {
                        const p = face.pose, steps = 24, points = []
                        const bend = (p.mouthTop + p.mouthBottom) / 2
                        const gap = (p.mouthBottom - p.mouthTop) / 2
                        for (let i = 0; i <= steps * 2; ++i) {
                            const u = -Math.cos(Math.PI * i / steps)
                            const inside = Math.sqrt(Math.max(0, 1 - u * u))
                            const wave = Math.sin(u * 8 + face.phase) * p.wobble * inside
                            const side = i <= steps ? -1 : 1
                            points.push(Qt.point(u * p.mouthWidth, bend * (1 - u * u) + side * gap * inside + wave))
                        }
                        return points
                    }
                }
            }
        }
    }
}
