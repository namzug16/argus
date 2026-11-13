import ArgumentParser
import ArgusCore
import Foundation

/// Implemented by results that have a nicer human rendering than indented JSON.
protocol TextRenderable {
    var text: String { get }
}
