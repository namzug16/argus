import AppKit
import CoreGraphics
import CoreText
import Foundation

/// Draws numbered rectangles for AX element bounds onto a captured image.
public enum Annotator {
    public static func draw(_ annotations: [Annotation], on captured: CapturedImage) throws -> CGImage {
        let image = captured.image
        let scale = Double(image.width) / max(captured.bounds.width, 1)
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw ArgusError(.captureFailed, "Cannot create annotation drawing context") }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let stroke = CGColor(red: 1, green: 0.15, blue: 0.35, alpha: 0.95)
        let font = CTFontCreateWithName("Menlo-Bold" as CFString, 11 * scale, nil)
        for annotation in annotations {
            guard let bounds = annotation.element.bounds else { continue }
            // AX is top-left origin in points; the bitmap context is bottom-left origin in pixels.
            let rect = CGRect(
                x: (bounds.x - captured.bounds.x) * scale,
                y: Double(image.height) - (bounds.y - captured.bounds.y + bounds.height) * scale,
                width: bounds.width * scale, height: bounds.height * scale)
            context.setStrokeColor(stroke)
            context.setLineWidth(1.5 * scale)
            context.stroke(rect)

            let text = NSAttributedString(string: "\(annotation.label)", attributes: [
                .font: font, .foregroundColor: NSColor.white,
            ])
            let line = CTLineCreateWithAttributedString(text)
            context.textPosition = .zero // image bounds are measured relative to the current text position
            let textBounds = CTLineGetImageBounds(line, context)
            let padding = 2 * scale
            let badge = CGRect(
                x: rect.minX, y: rect.maxY - textBounds.height - 2 * padding,
                width: textBounds.width + 2 * padding, height: textBounds.height + 2 * padding)
            context.setFillColor(stroke)
            context.fill(badge)
            context.textPosition = CGPoint(x: badge.minX + padding - textBounds.minX, y: badge.minY + padding - textBounds.minY)
            CTLineDraw(line, context)
        }
        guard let output = context.makeImage() else { throw ArgusError(.captureFailed, "Cannot render annotated image") }
        return output
    }
}
