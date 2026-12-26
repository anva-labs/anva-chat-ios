import XCTest
@testable import ChatListV2Model

/// `ChatListNode.selectChat(.previous/.next(unread: false))` and the Cmd+Alt+number chats, on display rows (top first).
final class ChatListV2ChatSelectionTests: XCTestCase {
    // Rows: the archive (not a chat), then chats 10, 11, 12.
    private let rows: [Int?] = [nil, 10, 11, 12]

    func test_nextIsTheRowBelowTheOpenChat() {
        XCTAssertEqual(chatListV2SteppedChatIndex(chats: rows, current: 11, step: .next), 3)
    }

    func test_previousIsTheRowAboveTheOpenChat() {
        XCTAssertEqual(chatListV2SteppedChatIndex(chats: rows, current: 11, step: .previous), 1)
    }

    func test_stepOntoARowThatIsNotAChatGoesNowhere() {
        XCTAssertNil(chatListV2SteppedChatIndex(chats: rows, current: 10, step: .previous))
    }

    func test_pastTheLastRowGoesNowhere() {
        XCTAssertNil(chatListV2SteppedChatIndex(chats: rows, current: 12, step: .next))
    }

    /// No open chat among the rows: the top row, when it is a chat (either direction).
    func test_withNoOpenChatTheTopRowIsChosen() {
        XCTAssertEqual(chatListV2SteppedChatIndex(chats: [20, 21], current: nil, step: .next), 0)
        XCTAssertEqual(chatListV2SteppedChatIndex(chats: [20, 21], current: 99, step: .previous), 0)
        XCTAssertNil(chatListV2SteppedChatIndex(chats: rows, current: nil, step: .next), "the archive is on top")
        XCTAssertNil(chatListV2SteppedChatIndex(chats: [Int?](), current: nil, step: .next))
    }

    /// A single row that is the open chat: the old list falls through to "the top row" and selects it again.
    func test_aSingleOpenRowSelectsItself() {
        XCTAssertEqual(chatListV2SteppedChatIndex(chats: [20], current: 20, step: .next), 0)
    }

    /// Cmd+Alt+N opens the N-th chat from the top (zero-based `index` here); `count` chats, oldest first as the engine
    /// lists them.
    func test_numberedChatCountsFromTheTop() {
        XCTAssertEqual(chatListV2NumberedChatIndex(index: 0, count: 10), 9)
        XCTAssertEqual(chatListV2NumberedChatIndex(index: 8, count: 10), 1)
        XCTAssertEqual(chatListV2NumberedChatIndex(index: 2, count: 3), 0)
        XCTAssertNil(chatListV2NumberedChatIndex(index: 3, count: 3), "fewer chats than the number")
    }

    /// Under single-peer isolation, a hidden forum ranked first must never be selected or occupy Cmd+Alt+1:
    /// the allowlisted chat ranked second becomes visible index 0 (Cmd+Alt+1), and Cmd+Alt+2 selects nothing.
    func test_visibleNumberedChatSkipsHiddenForumAndSelectsAllowedSecondChat() {
        let hiddenForum = -1001
        let allowedBot = 42
        let displayRows: [Int?] = [hiddenForum, allowedBot]

        XCTAssertEqual(
            chatListV2VisibleNumberedChatRow(chats: displayRows, index: 0, where: { $0 == allowedBot }),
            1
        )
        XCTAssertNil(
            chatListV2VisibleNumberedChatRow(chats: displayRows, index: 1, where: { $0 == allowedBot })
        )
        XCTAssertNil(
            chatListV2VisibleNumberedChatRow(chats: [hiddenForum], index: 0, where: { $0 == allowedBot })
        )
    }

    /// Unread jump under isolation only targets visible allowlisted unread chats and never jumps to hidden forums.
    func test_unreadChatJumpSkipsHiddenForumAndTargetsAllowedUnread() {
        let allowedBot = 42
        // Hidden forum at row 0 is excluded (`nil`); allowlisted unread bot sits at row 1.
        let filteredRows: [(chat: Int, isUnread: Bool)?] = [nil, (chat: allowedBot, isUnread: true)]

        XCTAssertEqual(chatListV2UnreadChatRow(chats: filteredRows, current: nil, step: .next), 1)
        XCTAssertEqual(chatListV2UnreadChatRow(chats: filteredRows, current: nil, step: .previous), 1)
        XCTAssertNil(chatListV2UnreadChatRow(chats: filteredRows, current: allowedBot, step: .next))
        XCTAssertNil(chatListV2UnreadChatRow(chats: filteredRows, current: allowedBot, step: .previous))

        let readRows: [(chat: Int, isUnread: Bool)?] = [nil, (chat: allowedBot, isUnread: false)]
        XCTAssertNil(chatListV2UnreadChatRow(chats: readRows, current: nil, step: .next))
    }
}
