import ApplicationServices
import Foundation

public struct Snapshot {
    public var elements: [ElementInfo]
    public var nodes: [AXNode]
    public var truncated: Bool
}
