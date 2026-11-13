import ApplicationServices
import Foundation

/// Bounded wait between polls that AXObserver notifications can cut short. Conditions are
/// always re-read from live AX state afterwards; a notification only reduces latency.
final class Wakeup {
    private var continuation: CheckedContinuation<Void, Never>?
    private var observer: AXObserver?
    private var observedPid: pid_t?

    static let notifications = [
        kAXWindowCreatedNotification, kAXUIElementDestroyedNotification, kAXFocusedUIElementChangedNotification,
        kAXFocusedWindowChangedNotification, kAXValueChangedNotification, kAXTitleChangedNotification,
        kAXCreatedNotification, kAXSheetCreatedNotification, kAXLayoutChangedNotification,
        kAXApplicationActivatedNotification, kAXApplicationDeactivatedNotification,
    ]

    /// Start observing `pid` (no-op if already observing it). Failures fall back to plain polling.
    func observe(pid: pid_t?) {
        guard pid != observedPid else { return }
        stop()
        guard let pid else { return }
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon else { return }
            let wakeup = Unmanaged<Wakeup>.fromOpaque(refcon).takeUnretainedValue()
            // The observer's run loop source is on the main run loop, so this runs on the main thread.
            MainActor.assumeIsolated { wakeup.signal() }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let created else { return }
        let app = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        for notification in Self.notifications {
            AXObserverAddNotification(created, app, notification as CFString, refcon)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .defaultMode)
        observer = created
        observedPid = pid
    }

    func stop() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        observer = nil
        observedPid = nil
    }

    /// Sleep up to `interval`, returning early on an AX notification (but never sooner than `minimum`).
    func wait(upTo interval: Duration, minimum: Duration = .milliseconds(15)) async {
        let started = ContinuousClock.now
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            Task { [weak self] in
                try? await Task.sleep(for: interval)
                self?.signal()
            }
        }
        let elapsed = ContinuousClock.now - started
        if elapsed < minimum { try? await Task.sleep(for: minimum - elapsed) }
    }

    func signal() {
        continuation?.resume()
        continuation = nil
    }
}
