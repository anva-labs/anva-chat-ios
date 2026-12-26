import XCTest
import Postbox
@testable import TelegramCore

final class AnvaDevOnlyPeerFilterTests: XCTestCase {
    private func cloudUser(_ rawId: Int64) -> EnginePeer.Id {
        return EnginePeer.Id(
            namespace: Namespaces.Peer.CloudUser,
            id: EnginePeer.Id.Id._internalFromInt64Value(rawId)
        )
    }

    private func cloudGroup(_ rawId: Int64) -> EnginePeer.Id {
        return EnginePeer.Id(
            namespace: Namespaces.Peer.CloudGroup,
            id: EnginePeer.Id.Id._internalFromInt64Value(rawId)
        )
    }

    private func cloudChannel(_ rawId: Int64) -> EnginePeer.Id {
        return EnginePeer.Id(
            namespace: Namespaces.Peer.CloudChannel,
            id: EnginePeer.Id.Id._internalFromInt64Value(rawId)
        )
    }

    func testDisabledWhenUnconfigured() {
        let resolved = AnvaDevOnlyPeerFilter.resolveAllowedPeerId(environment: [:], arguments: ["Telegram"])
        XCTAssertNil(resolved)
        XCTAssertTrue(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudUser(123456789), allowedPeerId: resolved))
        XCTAssertTrue(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudGroup(123456789), allowedPeerId: resolved))
        XCTAssertTrue(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudChannel(123456789), allowedPeerId: resolved))
    }

    func testInvalidValuesDisableFilter() {
        let invalidValues = ["", "   ", "0", "-1", "-123456789", "+123456789", "abc", "123abc", "12.34", "99999999999999999999999", "١٢٣٤"]
        for value in invalidValues {
            XCTAssertNil(
                AnvaDevOnlyPeerFilter.resolveAllowedPeerId(
                    environment: [AnvaDevOnlyPeerFilter.environmentVariable: value],
                    arguments: ["Telegram"]
                ),
                "Expected env value '\(value)' to be rejected"
            )
            XCTAssertNil(
                AnvaDevOnlyPeerFilter.resolveAllowedPeerId(
                    environment: [:],
                    arguments: ["Telegram", AnvaDevOnlyPeerFilter.commandLineArgument, value]
                ),
                "Expected CLI value '\(value)' to be rejected"
            )
        }
    }

    func testEnvironmentVariableResolvesPositiveCloudUserId() {
        let resolved = AnvaDevOnlyPeerFilter.resolveAllowedPeerId(
            environment: [AnvaDevOnlyPeerFilter.environmentVariable: " 123456789 "],
            arguments: ["Telegram"]
        )
        XCTAssertEqual(resolved, self.cloudUser(123456789))
    }

    func testCommandLineArgumentOverridesEnvironmentVariable() {
        let resolved = AnvaDevOnlyPeerFilter.resolveAllowedPeerId(
            environment: [AnvaDevOnlyPeerFilter.environmentVariable: "123456789"],
            arguments: ["Telegram", AnvaDevOnlyPeerFilter.commandLineArgument, "987654321"]
        )
        XCTAssertEqual(resolved, self.cloudUser(987654321))
    }

    func testInvalidOrMissingCommandLineArgumentDoesNotFallBackToEnvironment() {
        let invalidCli = AnvaDevOnlyPeerFilter.resolveAllowedPeerId(
            environment: [AnvaDevOnlyPeerFilter.environmentVariable: "123456789"],
            arguments: ["Telegram", AnvaDevOnlyPeerFilter.commandLineArgument, "not-an-id"]
        )
        XCTAssertNil(invalidCli)

        let missingCliValue = AnvaDevOnlyPeerFilter.resolveAllowedPeerId(
            environment: [AnvaDevOnlyPeerFilter.environmentVariable: "123456789"],
            arguments: ["Telegram", AnvaDevOnlyPeerFilter.commandLineArgument]
        )
        XCTAssertNil(missingCliValue)
    }

    func testMatchesOnlyExactCloudUserPeer() {
        let allowed = self.cloudUser(123456789)
        XCTAssertTrue(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudUser(123456789), allowedPeerId: allowed))
        XCTAssertFalse(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudUser(987654321), allowedPeerId: allowed))
        XCTAssertFalse(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudGroup(123456789), allowedPeerId: allowed))
        XCTAssertFalse(AnvaDevOnlyPeerFilter.isPeerAllowed(self.cloudChannel(123456789), allowedPeerId: allowed))
    }

    func testPeerId56BitUpperBound() {
        let maxValid: Int64 = 0x00ff_ffff_ffff_ffff
        XCTAssertEqual(
            AnvaDevOnlyPeerFilter.parsePeerId(String(maxValid)),
            self.cloudUser(maxValid)
        )
        XCTAssertNil(AnvaDevOnlyPeerFilter.parsePeerId(String(maxValid + 1)))
        XCTAssertNil(AnvaDevOnlyPeerFilter.parsePeerId(String(Int64.max)))
    }
}
