import ArgumentParser
import ArgusCore
import Foundation

extension ExitCode {
    init(_ code: ArgusExitCode) { self.init(code.rawValue) }
}

/// Runs a command body on the main actor, prints its single result object, and exits with its code.
@MainActor
func execute<Result: Encodable>(
    _ options: OutputOptions, _ body: @MainActor () async throws -> (Result, ArgusExitCode)
) async throws {
    Log.quiet = options.quiet
    do {
        let (result, code) = try await body()
        Output.emit(result, format: options.format)
        if code != .success { throw ExitCode(code) }
    } catch let exit as ExitCode {
        throw exit
    } catch {
        let error = ArgusError.wrap(error)
        Output.emitError(error, format: options.format)
        throw ExitCode(exitCode(for: error))
    }
}

func exitCode(for error: ArgusError) -> ArgusExitCode {
    switch error.code {
    case .invalidArguments, .invalidConfiguration: .invalidInput
    case .appNotFound, .prepareFailed: .blocked
    case .timeout: .timedOut
    default: .runtimeError
    }
}
