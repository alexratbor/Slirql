import AppKit

enum StatusIcon {
    /// Draws a crisp bird footprint glyph for the menu bar.
    /// Points left when collapsed (`isOpen == false`) and right when expanded (`isOpen == true`).
    static func chevron(
        isOpen: Bool,
        isSecondary: Bool = false,
        accessibilityDescription: String
    ) -> NSImage {
        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let w = rect.width
            let yOffset: CGFloat = isSecondary ? 0.6 : -0.4
            func px(_ x: CGFloat) -> CGFloat {
                isOpen ? (w - x) : x
            }
            func py(_ y: CGFloat) -> CGFloat {
                y + yOffset
            }

            let path = NSBezierPath()

            // Rear toe / hallux on the right (when pointing left) with pinched neck
            path.move(to: NSPoint(x: px(20.8), y: py(9.0)))
            path.curve(
                to: NSPoint(x: px(16.6), y: py(9.8)),
                controlPoint1: NSPoint(x: px(20.6), y: py(10.3)),
                controlPoint2: NSPoint(x: px(18.2), y: py(10.3))
            )
            path.curve(
                to: NSPoint(x: px(14.2), y: py(11.2)),
                controlPoint1: NSPoint(x: px(15.6), y: py(10.0)),
                controlPoint2: NSPoint(x: px(14.8), y: py(10.6))
            )

            // Upper toe (shorter than middle toe, subtle bulge before stepped sharp claw)
            path.curve(
                to: NSPoint(x: px(6.2), y: py(14.5)),
                controlPoint1: NSPoint(x: px(11.4), y: py(12.6)),
                controlPoint2: NSPoint(x: px(8.5), y: py(14.0))
            )
            path.line(to: NSPoint(x: px(5.7), y: py(14.7)))
            path.line(to: NSPoint(x: px(4.6), y: py(15.6)))
            path.line(to: NSPoint(x: px(5.3), y: py(14.3)))
            path.line(to: NSPoint(x: px(5.5), y: py(13.8)))
            path.curve(
                to: NSPoint(x: px(11.0), y: py(10.5)),
                controlPoint1: NSPoint(x: px(7.3), y: py(12.6)),
                controlPoint2: NSPoint(x: px(9.4), y: py(11.4))
            )

            // Rounded U-notch between upper and middle toes
            path.curve(
                to: NSPoint(x: px(10.6), y: py(9.85)),
                controlPoint1: NSPoint(x: px(11.8), y: py(9.9)),
                controlPoint2: NSPoint(x: px(11.4), y: py(9.85))
            )

            // Middle toe (longest, straight left, stepped claw)
            path.curve(
                to: NSPoint(x: px(3.2), y: py(9.85)),
                controlPoint1: NSPoint(x: px(7.5), y: py(9.95)),
                controlPoint2: NSPoint(x: px(4.8), y: py(10.05))
            )
            path.line(to: NSPoint(x: px(2.5), y: py(9.45)))
            path.line(to: NSPoint(x: px(0.8), y: py(9.0)))
            path.line(to: NSPoint(x: px(2.5), y: py(8.55)))
            path.line(to: NSPoint(x: px(3.2), y: py(8.15)))
            path.curve(
                to: NSPoint(x: px(10.6), y: py(8.15)),
                controlPoint1: NSPoint(x: px(4.8), y: py(7.95)),
                controlPoint2: NSPoint(x: px(7.5), y: py(8.05))
            )

            // Rounded U-notch between middle and lower toes
            path.curve(
                to: NSPoint(x: px(11.0), y: py(7.5)),
                controlPoint1: NSPoint(x: px(11.4), y: py(8.15)),
                controlPoint2: NSPoint(x: px(11.8), y: py(8.1))
            )

            // Lower toe (symmetric, shorter than middle toe, stepped sharp claw)
            path.curve(
                to: NSPoint(x: px(5.5), y: py(4.2)),
                controlPoint1: NSPoint(x: px(9.4), y: py(6.6)),
                controlPoint2: NSPoint(x: px(7.3), y: py(5.4))
            )
            path.line(to: NSPoint(x: px(5.3), y: py(3.7)))
            path.line(to: NSPoint(x: px(4.6), y: py(2.4)))
            path.line(to: NSPoint(x: px(5.7), y: py(3.3)))
            path.line(to: NSPoint(x: px(6.2), y: py(3.5)))
            path.curve(
                to: NSPoint(x: px(14.2), y: py(6.8)),
                controlPoint1: NSPoint(x: px(8.5), y: py(4.0)),
                controlPoint2: NSPoint(x: px(11.4), y: py(5.4))
            )

            // Back along rear toe bottom
            path.curve(
                to: NSPoint(x: px(16.6), y: py(8.2)),
                controlPoint1: NSPoint(x: px(14.8), y: py(7.4)),
                controlPoint2: NSPoint(x: px(15.6), y: py(8.0))
            )
            path.curve(
                to: NSPoint(x: px(20.8), y: py(9.0)),
                controlPoint1: NSPoint(x: px(18.2), y: py(7.7)),
                controlPoint2: NSPoint(x: px(20.6), y: py(7.7))
            )

            path.close()

            NSColor.labelColor.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }
}
