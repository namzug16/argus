import ArgumentParser
import ArgusCore
import Foundation

struct OutputOptions: ParsableArguments {
    @Option(help: "Output format. JSON (default) prints exactly one object on stdout.")
    var format: OutputFormat = .json

    @Flag(help: "Suppress progress logs on stderr.")
    var quiet = false
}
