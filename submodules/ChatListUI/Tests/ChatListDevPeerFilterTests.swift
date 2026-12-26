#if DEBUG
import XCTest
import TelegramCore
@testable import ChatListUI

final class ChatListDevPeerFilterTests: XCTestCase {
    private func makeUser(_ id: Int64) -> EnginePeer {
        return .user(TelegramUser(
            id: EnginePeer.Id(namespace: Namespaces.Peer.CloudUser, id: EnginePeer.Id.Id._internalFromInt64Value(id)),
            accessHash: nil,
            firstName: "User",
            lastName: nil,
            username: nil,
            phone: nil,
            photo: [],
            botInfo: nil,
            restrictionInfo: nil,
            flags: [],
            emojiStatus: nil,
            usernames: [],
            storiesHidden: nil,
            nameColor: nil,
            backgroundEmojiId: nil,
            profileColor: nil,
            profileBackgroundEmojiId: nil,
            subscriberCount: nil,
            verificationIconFileId: nil
        ))
    }

    private func makeStoryItem(peer: EnginePeer) -> EngineStorySubscriptions.Item {
        return EngineStorySubscriptions.Item(
            peer: peer,
            hasUnseen: true,
            hasUnseenCloseFriends: false,
            hasLiveItems: false,
            hasPending: false,
            storyCount: 1,
            unseenCount: 1,
            lastTimestamp: 100
        )
    }

    func testEntryFilterAllowsOnlyMatchingTopPeerAndStructuralEntries() {
        let allowed = self.makeUser(42)
        let other = self.makeUser(99)

        XCTAssertTrue(chatListDevPeerFilterAllowsEntry(.HeaderEntry, allowedPeerId: allowed.id))
        XCTAssertTrue(chatListDevPeerFilterAllowsEntry(.TopPeer(index: 0, peer: .peer(allowed)), allowedPeerId: allowed.id))
        XCTAssertFalse(chatListDevPeerFilterAllowsEntry(.TopPeer(index: 0, peer: .peer(other)), allowedPeerId: allowed.id))
        XCTAssertFalse(chatListDevPeerFilterAllowsEntry(
            .TopPeer(index: 0, peer: .channelDirectMessages(channel: other, monoforum: allowed)),
            allowedPeerId: allowed.id
        ))
        XCTAssertTrue(chatListDevPeerFilterAllowsEntry(.TopPeer(index: 0, peer: .peer(other)), allowedPeerId: nil))
    }

    func testStorySubscriptionsFilterKeepsOnlyAllowedPeerAndClearsHasMoreToken() {
        let account = self.makeUser(1)
        let allowed = self.makeUser(42)
        let other = self.makeUser(99)
        let subscriptions = EngineStorySubscriptions(
            accountItem: self.makeStoryItem(peer: account),
            items: [self.makeStoryItem(peer: other), self.makeStoryItem(peer: allowed)],
            hasMoreToken: "next-page"
        )

        let filtered = chatListDevPeerFilterStorySubscriptions(
            subscriptions,
            accountPeerId: account.id,
            allowedPeerId: allowed.id
        )
        XCTAssertNil(filtered.accountItem)
        XCTAssertEqual(filtered.items.map(\.peer.id), [allowed.id])
        XCTAssertNil(filtered.hasMoreToken)

        let passthrough = chatListDevPeerFilterStorySubscriptions(
            subscriptions,
            accountPeerId: account.id,
            allowedPeerId: nil
        )
        XCTAssertEqual(passthrough, subscriptions)
    }
}
#endif
