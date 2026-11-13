import Foundation

nonisolated struct DynamicCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }

    init(_ string: String) { stringValue = string }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

nonisolated extension KeyedDecodingContainer where Key == DynamicCodingKey {
    /// The single variant key of a tagged object, ignoring known modifier keys.
    func variantKey(ignoring modifiers: Set<String> = []) throws -> DynamicCodingKey {
        let keys = allKeys.filter { !modifiers.contains($0.stringValue) }
        guard keys.count == 1, let key = keys.first else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: codingPath, debugDescription: "Expected exactly one variant key, found \(keys.map(\.stringValue))"))
        }
        return key
    }
}
