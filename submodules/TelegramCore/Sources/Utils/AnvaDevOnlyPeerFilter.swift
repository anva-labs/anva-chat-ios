import Foundation
import Postbox

/// Debug-only allowlist restricting the app to a single Telegram user or bot peer.
///
/// Activated via `--anva-dev-only-peer-id <id>` (takes precedence) or
/// `ANVA_DEV_ONLY_PEER_ID=<id>` in the process environment. In release builds every
/// method compiles down to a no-op returning `nil` / `false` / `true`.
public enum AnvaDevOnlyPeerFilter {
    public static let environmentVariable = "ANVA_DEV_ONLY_PEER_ID"
    public static let commandLineArgument = "--anva-dev-only-peer-id"

    /// Resolves the allowed peer ID from explicit environment and launch arguments.
    ///
    /// If the CLI flag is present its value wins without falling back to the
    /// environment variable, so an invalid or missing CLI value disables the filter.
    public static func resolveAllowedPeerId(
        environment: [String: String],
        arguments: [String]
    ) -> EnginePeer.Id? {
        #if DEBUG
        if let index = arguments.firstIndex(of: Self.commandLineArgument) {
            let valueIndex = index + 1
            guard valueIndex < arguments.count else {
                return nil
            }
            return Self.parsePeerId(arguments[valueIndex])
        }
        if let rawValue = environment[Self.environmentVariable] {
            return Self.parsePeerId(rawValue)
        }
        return nil
        #else
        return nil
        #endif
    }

    /// Parses a strictly positive ASCII integer user/bot ID within `PeerId.Id`'s 56-bit range
    /// into a `CloudUser` peer ID.
    public static func parsePeerId(_ rawValue: String) -> EnginePeer.Id? {
        #if DEBUG
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.allSatisfy({ $0.isASCII && $0.isNumber }),
              let rawId = Int64(trimmed),
              (1 ... Self.maxPeerIdValue).contains(rawId) else {
            return nil
        }
        return EnginePeer.Id(
            namespace: Namespaces.Peer.CloudUser,
            id: EnginePeer.Id.Id._internalFromInt64Value(rawId)
        )
        #else
        return nil
        #endif
    }

    /// The active allowlisted peer ID for the current process, or `nil` when disabled.
    public static var allowedPeerId: EnginePeer.Id? {
        #if DEBUG
        return self.cachedAllowedPeerId
        #else
        return nil
        #endif
    }

    /// Whether single-peer isolation mode is active for the current process.
    public static var isActive: Bool {
        #if DEBUG
        return self.allowedPeerId != nil
        #else
        return false
        #endif
    }

    /// Returns `true` when isolation mode is disabled or `peerId` matches the allowlist.
    public static func isPeerAllowed(_ peerId: EnginePeer.Id) -> Bool {
        #if DEBUG
        return Self.isPeerAllowed(peerId, allowedPeerId: self.allowedPeerId)
        #else
        return true
        #endif
    }

    /// Pure variant of `isPeerAllowed(_:)` against an explicit `allowedPeerId`.
    public static func isPeerAllowed(_ peerId: EnginePeer.Id, allowedPeerId: EnginePeer.Id?) -> Bool {
        #if DEBUG
        guard let allowedPeerId else {
            return true
        }
        return peerId == allowedPeerId
        #else
        return true
        #endif
    }

    #if DEBUG
    private static let maxPeerIdValue: Int64 = 0x00ff_ffff_ffff_ffff

    private static let cachedAllowedPeerId: EnginePeer.Id? = {
        let info = ProcessInfo.processInfo
        return Self.resolveAllowedPeerId(environment: info.environment, arguments: info.arguments)
    }()
    #endif
}
