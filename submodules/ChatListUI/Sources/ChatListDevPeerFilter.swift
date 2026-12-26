#if DEBUG
import TelegramCore

/// Single source of truth for deciding whether a chat-list row is visible under `AnvaDevOnlyPeerFilter`.
public func chatListDevPeerFilterAllowsEntry(
    _ entry: ChatListNodeEntry,
    allowedPeerId: EnginePeer.Id? = AnvaDevOnlyPeerFilter.allowedPeerId
) -> Bool {
    guard let allowedPeerId else {
        return true
    }
    switch entry {
    case let .PeerEntry(peerEntry):
        return AnvaDevOnlyPeerFilter.isPeerAllowed(peerEntry.peer.peerId, allowedPeerId: allowedPeerId)
    case let .ContactEntry(contactEntry):
        return AnvaDevOnlyPeerFilter.isPeerAllowed(contactEntry.peer.id, allowedPeerId: allowedPeerId)
    case let .TopPeer(_, topPeer):
        switch topPeer {
        case let .peer(peer):
            return AnvaDevOnlyPeerFilter.isPeerAllowed(peer.id, allowedPeerId: allowedPeerId)
        case let .channelDirectMessages(channel, monoforum):
            return AnvaDevOnlyPeerFilter.isPeerAllowed(channel.id, allowedPeerId: allowedPeerId)
                && AnvaDevOnlyPeerFilter.isPeerAllowed(monoforum.id, allowedPeerId: allowedPeerId)
        }
    case .GroupReferenceEntry, .ArchiveIntro, .SectionHeader:
        return false
    case .HeaderEntry, .HoleEntry, .EmptyIntro, .AdditionalCategory:
        return true
    }
}

/// Single source of truth for filtering chat-list story subscriptions (regular and archive) under `AnvaDevOnlyPeerFilter`.
public func chatListDevPeerFilterStorySubscriptions(
    _ subscriptions: EngineStorySubscriptions,
    accountPeerId: EnginePeer.Id,
    allowedPeerId: EnginePeer.Id? = AnvaDevOnlyPeerFilter.allowedPeerId
) -> EngineStorySubscriptions {
    guard let allowedPeerId else {
        return subscriptions
    }
    return EngineStorySubscriptions(
        accountItem: AnvaDevOnlyPeerFilter.isPeerAllowed(accountPeerId, allowedPeerId: allowedPeerId) ? subscriptions.accountItem : nil,
        items: subscriptions.items.filter { AnvaDevOnlyPeerFilter.isPeerAllowed($0.peer.id, allowedPeerId: allowedPeerId) },
        hasMoreToken: nil
    )
}
#endif
