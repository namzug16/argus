import Foundation

/// Type-erased result so one command can return different report shapes, keeping their text rendering.
struct AnyEncodable: Encodable, TextRenderable {
    private let encodeValue: (any Encoder) throws -> Void
    let text: String

    init(_ value: some Encodable, format: OutputFormat) {
        encodeValue = value.encode
        text = format == .text ? ((value as? any TextRenderable)?.text ?? Output.json(value)) : ""
    }

    func encode(to encoder: any Encoder) throws { try encodeValue(encoder) }
}
