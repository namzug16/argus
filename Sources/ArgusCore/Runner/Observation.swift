import Foundation

/// One evaluation of a condition against live state.
nonisolated struct Observation {
    var satisfied: Bool
    /// Why it is not satisfied (or, for `not`, why the inner condition held).
    var detail: String?
}
