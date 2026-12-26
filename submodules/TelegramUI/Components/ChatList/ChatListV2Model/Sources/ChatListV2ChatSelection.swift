import Foundation

/// A step from the open chat (`ChatListSelectionOption.previous/.next`): up or down the list.
public enum ChatListV2ChatStep {
    case previous
    case next
}

/// `ChatListNode.selectChat(.previous/.next(unread: false))` (Alt+↑/↓ on iPad): the display index of the row above
/// (`previous`) or below (`next`) the open chat. `chats` holds each display row's chat, top first, nil for a row that is
/// not a chat (the archive); `current` is the open chat's. A step onto a row that is not a chat, or past either end, goes
/// nowhere. With no open chat among the rows (or a single row), the top row when it is a chat.
public func chatListV2SteppedChatIndex<Chat: Equatable>(chats: [Chat?], current: Chat?, step: ChatListV2ChatStep) -> Int? {
    if let current, chats.count > 1, let currentIndex = chats.firstIndex(where: { $0 == current }) {
        let target: Int
        switch step {
        case .previous:
            target = currentIndex - 1
        case .next:
            target = currentIndex + 1
        }
        guard target >= 0 && target < chats.count, chats[target] != nil else {
            return nil
        }
        return target
    }
    if let first = chats.first, first != nil {
        return 0
    }
    return nil
}

/// Cmd+Alt+N (`ChatListNode.selectChat(.index(N - 1))`): the position, in the engine's oldest-first list of `count` chats,
/// of the `index`-th chat from the top (zero-based); nil past the last. (The old list read `items[9 - index - 1]` of a
/// ten-chat window, one row off and out of bounds under nine chats.)
public func chatListV2NumberedChatIndex(index: Int, count: Int) -> Int? {
    guard index >= 0 && index < count else {
        return nil
    }
    return count - 1 - index
}

/// Cmd+Alt+N over a top-first display list whose rows may include non-chat items or filtered-out peers:
/// returns the display row index of the `index`-th chat satisfying `isAllowed` (zero-based), or nil when fewer exist.
public func chatListV2VisibleNumberedChatRow<Chat>(
    chats: [Chat?],
    index: Int,
    where isAllowed: (Chat) -> Bool = { _ in true }
) -> Int? {
    guard index >= 0 else {
        return nil
    }
    var remaining = index
    for (row, chat) in chats.enumerated() {
        guard let chat, isAllowed(chat) else {
            continue
        }
        if remaining == 0 {
            return row
        }
        remaining -= 1
    }
    return nil
}

/// Next/previous unread chat jump over a top-first visible list of `(chat, isUnread)` rows.
/// `previous` steps upward (toward row 0); `next` steps downward (toward the end). With no open chat in `chats`,
/// selects the first unread row from the top.
public func chatListV2UnreadChatRow<Chat: Equatable>(
    chats: [(chat: Chat, isUnread: Bool)?],
    current: Chat?,
    step: ChatListV2ChatStep
) -> Int? {
    if let current, let currentIndex = chats.firstIndex(where: { $0?.chat == current }) {
        switch step {
        case .previous:
            if currentIndex > 0 {
                for row in stride(from: currentIndex - 1, through: 0, by: -1) {
                    if chats[row]?.isUnread == true {
                        return row
                    }
                }
            }
            return nil
        case .next:
            if currentIndex + 1 < chats.count {
                for row in (currentIndex + 1) ..< chats.count {
                    if chats[row]?.isUnread == true {
                        return row
                    }
                }
            }
            return nil
        }
    }
    return chats.firstIndex(where: { $0?.isUnread == true })
}
