import AppKit
import SlirqlCore

enum StatusIcon {
    /// Draws a crisp bird footprint glyph for the menu bar.
    /// Points left when collapsed (`isOpen == false`) and right when expanded (`isOpen == true`).
    static func chevron(
        isOpen: Bool,
        isSecondary: Bool = false,
        colorStyle: IconColorStyle = .system,
        accessibilityDescription: String
    ) -> NSImage {
        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let path = footprintPath(in: rect, isOpen: isOpen, isSecondary: isSecondary)
            fillFootprint(path, bounds: rect, colorStyle: colorStyle)
            return true
        }
        image.isTemplate = (colorStyle == .system)
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    /// Draws a compact footprint swatch for the context menu color selector.
    static func menuSwatch(for colorStyle: IconColorStyle) -> NSImage {
        let size = NSSize(width: 18, height: 15)
        let image = NSImage(size: size, flipped: false) { _ in
            NSGraphicsContext.saveGraphicsState()
            let scaleTransform = NSAffineTransform()
            scaleTransform.scaleX(by: 18.0 / 22.0, yBy: 15.0 / 18.0)
            scaleTransform.concat()

            let baseRect = NSRect(x: 0, y: 0, width: 22, height: 18)
            let path = footprintPath(in: baseRect, isOpen: false, isSecondary: false)
            fillFootprint(path, bounds: baseRect, colorStyle: colorStyle)

            NSGraphicsContext.restoreGraphicsState()
            return true
        }
        image.isTemplate = (colorStyle == .system)
        return image
    }

    private static func fillFootprint(
        _ path: NSBezierPath,
        bounds: NSRect,
        colorStyle: IconColorStyle
    ) {
        switch colorStyle {
        case .system:
            NSColor.labelColor.setFill()
            path.fill()
        case .canary:
            NSGraphicsContext.saveGraphicsState()
            path.addClip()
            let gradient = NSGradient(
                starting: NSColor(srgbRed: 1.0, green: 0.88, blue: 0.22, alpha: 1.0),
                ending: NSColor(srgbRed: 0.96, green: 0.70, blue: 0.0, alpha: 1.0)
            )
            gradient?.draw(in: bounds, angle: -90)
            NSGraphicsContext.restoreGraphicsState()

            // Subtle warm amber outline so the canary glyph stays crisp on light menu bars
            NSColor(srgbRed: 0.45, green: 0.30, blue: 0.0, alpha: 0.32).setStroke()
            path.lineWidth = 0.5
            path.stroke()
        }
    }

    private static func footprintPath(
        in rect: NSRect,
        isOpen: Bool,
        isSecondary: Bool
    ) -> NSBezierPath {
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
        return path
    }
}
