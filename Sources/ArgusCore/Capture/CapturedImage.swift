import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

/// A captured image plus the screen-point rectangle it depicts (used to place AX overlays).
public struct CapturedImage {
    public var image: CGImage
    public var bounds: Rect
}
