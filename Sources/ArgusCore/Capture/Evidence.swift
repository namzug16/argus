import ApplicationServices
import Foundation

/// Screenshot + overlay + AX dump capture, shared by `argus screenshot` and failure artifacts.
public enum Evidence {
    public enum Subject {
        case window(AXNode)
        case element(AXNode)
        case screen
    }

    /// Writes `<base>.png`, and with `annotate` also `<base>.annotated.png` + `<base>.annotations.json`.
    /// With `tree`, writes `<base>.ax.json`. Fails only when the plain screenshot itself fails.
    public static func capture(
        _ subject: Subject, pid: pid_t?, base: URL, annotate: Bool, tree: Bool
    ) async throws -> (EvidencePaths, [Annotation]) {
        var paths = EvidencePaths()
        let captured: CapturedImage
        let annotationRoot: AXNode?
        switch subject {
        case let .window(window):
            guard let pid, let frame = window.frame else {
                throw ArgusError(.captureFailed, "The window exposes no frame, so it cannot be captured",
                                 hint: "It may be minimized, closing, or on another Space; try --screen.")
            }
            captured = try await ScreenCapture.window(pid: pid, frame: frame)
            annotationRoot = window
        case let .element(element):
            guard let frame = element.frame, !frame.isEmpty else {
                throw ArgusError(.captureFailed, "The element has no on-screen frame, so it cannot be captured",
                                 hint: "Capture its window instead (omit --selector), or scroll it into view first.")
            }
            captured = try await ScreenCapture.region(frame)
            annotationRoot = element
        case .screen:
            captured = try await ScreenCapture.region(nil)
            annotationRoot = pid.map(AXNode.application)
        }
        paths.bounds = captured.bounds
        let png = base.appendingPathExtension("png")
        try PNGWriter.write(captured.image, to: png)
        paths.screenshot = png.path

        var annotations: [Annotation] = []
        if annotate, let annotationRoot {
            annotations = annotationsFor(root: annotationRoot, within: captured.bounds)
            do {
                let annotated = base.appendingPathExtension("annotated.png")
                try PNGWriter.write(try Annotator.draw(annotations, on: captured), to: annotated)
                paths.annotatedScreenshot = annotated.path
                let sidecar = base.appendingPathExtension("annotations.json")
                try JSONFiles.write(annotations, to: sidecar)
                paths.annotations = sidecar.path
            } catch {
                paths.errors = (paths.errors ?? []) + [ArgusError.wrap(error)]
            }
        }
        if tree, let pid {
            do {
                let axURL = base.appendingPathExtension("ax.json")
                try writeTree(pid: pid, to: axURL)
                paths.accessibilityTree = axURL.path
            } catch {
                paths.errors = (paths.errors ?? []) + [ArgusError.wrap(error)]
            }
        }
        return (paths, annotations)
    }

    public static func writeTree(pid: pid_t, to url: URL) throws {
        let snapshot = Inspector.snapshot(root: .application(pid), includeMenuBar: false)
        try JSONFiles.write(Inspector.nest(snapshot.elements), to: url)
    }

    /// Actionable elements whose bounds intersect the captured area, numbered from 1.
    static func annotationsFor(root: AXNode, within area: Rect) -> [Annotation] {
        let snapshot = Inspector.snapshot(root: root)
        let visible = snapshot.elements.filter { element in
            guard Inspector.isActionable(element), let bounds = element.bounds, !bounds.isEmpty else { return false }
            return bounds.cgRect.intersects(area.cgRect)
        }
        return visible.enumerated().map { index, element in
            var element = element
            element.selectorCandidates = Inspector.candidates(for: element, in: snapshot.elements)
            return Annotation(label: index + 1, element: element)
        }
    }
}
