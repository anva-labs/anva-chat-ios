import XCTest
import UIKit
import UniformTypeIdentifiers
import TelegramCore
import TextFormat
import Pasteboard
@testable import InstantPageUI

final class InstantPageSelectionPlainTextTests: XCTestCase {
    private let bodyFont = UIFont.systemFont(ofSize: 17.0)
    private let boldFont = UIFont.boldSystemFont(ofSize: 17.0)
    private let italicFont = UIFont.italicSystemFont(ofSize: 17.0)
    private let monoFont = UIFont.monospacedSystemFont(ofSize: 15.0, weight: .regular)

    private func makeTextItem(_ attributed: NSAttributedString, y: CGFloat = 0.0) -> InstantPageTextItem {
        let (item, _, _) = layoutTextItemWithString(
            attributed,
            boundingWidth: 320.0,
            offset: CGPoint(x: 0.0, y: y)
        )
        return item!
    }

    private func makeHighlightedBashCodeItem(
        text: String,
        highlights: [(String, UIColor)],
        y: CGFloat = 0.0
    ) -> InstantPageTextItem {
        let attributed = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: self.monoFont,
                .foregroundColor: UIColor.label,
            ]
        )
        let nsText = text as NSString
        var entities: [MessageSyntaxHighlight.Entity] = []
        for (token, color) in highlights {
            let range = nsText.range(of: token)
            XCTAssertNotEqual(range.location, NSNotFound, "Token \(token) not found in test fixture")
            entities.append(MessageSyntaxHighlight.Entity(
                color: Int32(bitPattern: color.rgb),
                range: range.location ..< (range.location + range.length)
            ))
        }
        let cache = CachedMessageSyntaxHighlight(values: [
            CachedMessageSyntaxHighlight.Spec(language: "bash", text: text): MessageSyntaxHighlight(entities: entities)
        ])
        applyInstantPageSyntaxHighlight(to: attributed, language: "bash", cache: cache)
        return self.makeTextItem(attributed, y: y)
    }

    func testHighlightedCodeBlockSelectionProducesPlainText() {
        let code = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState \n# 状态检测 Yes\necho `date` && foo_bar * baz"
        let item = self.makeHighlightedBashCodeItem(
            text: code,
            highlights: [
                ("4", .systemPurple),
                ("|", .systemBrown),
                ("# 状态检测 Yes", .systemGray),
            ]
        )
        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: item, frameOrigin: .zero)
        ])

        let currentText = try! XCTUnwrap(adapter.currentText)
        let nsCurrent = currentText.string as NSString

        let singleLine = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState "
        let singleRange = nsCurrent.range(of: singleLine)
        XCTAssertEqual(currentText.attributedSubstring(from: singleRange).string, singleLine)

        let multiLine = "-d 4 | grep AppleClamshellState \n# 状态检测 Yes\necho `date` && foo_bar * baz"
        let multiRange = nsCurrent.range(of: multiLine)
        XCTAssertEqual(currentText.attributedSubstring(from: multiRange).string, multiLine)
    }

    func testRichParagraphSelectionProducesPlainTextWithoutPlaceholders() {
        let attributed = NSMutableAttributedString()
        attributed.append(NSAttributedString(string: "Run ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: "displaysleep 2", attributes: [.font: self.monoFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: " ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: "bold", attributes: [.font: self.boldFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: " ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: "italic", attributes: [.font: self.italicFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: " ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: "strike", attributes: [
            .font: self.bodyFont,
            .foregroundColor: UIColor.label,
            .strikethroughStyle: NSUnderlineStyle.single.rawValue,
        ]))
        attributed.append(NSAttributedString(string: " ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        attributed.append(NSAttributedString(string: "docs", attributes: [
            .font: self.bodyFont,
            .foregroundColor: UIColor.systemBlue,
            NSAttributedString.Key(rawValue: TelegramTextAttributes.URL): InstantPageUrlItem(url: "https://example.com", webpageId: nil),
        ]))
        attributed.append(NSAttributedString(string: instantPageInlineAttachmentPlaceholder, attributes: [
            .font: self.bodyFont,
            ChatTextInputAttributes.customEmoji: ChatTextInputTextCustomEmojiAttribute(interactivelySelectedFromPackId: nil, fileId: 12345, file: nil),
        ]))
        attributed.append(NSAttributedString(string: "done", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))

        let item = self.makeTextItem(attributed)
        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: item, frameOrigin: .zero)
        ])

        let selected = adapter.currentText!.string
        XCTAssertEqual(selected, "Run displaysleep 2 bold italic strike docs done")
        XCTAssertFalse(selected.contains(instantPageInlineAttachmentPlaceholder))
        XCTAssertFalse(selected.contains("`"))
        XCTAssertFalse(selected.contains("**"))
    }

    func testMixedMultiBlockSelectionProducesPlainText() {
        let paragraphAttributed = NSMutableAttributedString()
        paragraphAttributed.append(NSAttributedString(string: "Verify", attributes: [.font: self.boldFont, .foregroundColor: UIColor.label]))
        paragraphAttributed.append(NSAttributedString(string: " with ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        paragraphAttributed.append(NSAttributedString(string: "ssh", attributes: [.font: self.monoFont, .foregroundColor: UIColor.label]))
        let paragraphItem = self.makeTextItem(paragraphAttributed, y: 0.0)

        let code = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState"
        let codeItem = self.makeHighlightedBashCodeItem(
            text: code,
            highlights: [("4", .systemPurple), ("|", .systemBrown)],
            y: 40.0
        )

        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: paragraphItem, frameOrigin: .zero),
            InstantPageMultiTextAdapter.Entry(item: codeItem, frameOrigin: CGPoint(x: 0.0, y: 40.0)),
        ])

        let selected = adapter.currentText!.string
        XCTAssertEqual(selected, "Verify with ssh\n\nioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState")
        XCTAssertFalse(selected.contains("```"))
        XCTAssertFalse(selected.contains("`"))
        XCTAssertFalse(selected.contains("**"))
    }

    func testPlainTextPasteboardItemWritesOnlyUTF8PlainText() {
        let plainText = "Verify with ssh\n\nioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState"
        let plainItem = messageTextPasteboardItem(plainText, entities: nil)
        XCTAssertEqual(Set(plainItem.keys), Set([UTType.utf8PlainText.identifier]))
        XCTAssertEqual(plainItem[UTType.utf8PlainText.identifier] as? String, plainText)
        XCTAssertNil(plainItem[UTType.rtf.identifier])
        XCTAssertNil(plainItem[telegramTextPasteboardType])

        // Whole-message copy passes entities and retains RTF + telegramText representations.
        let formattedItem = messageTextPasteboardItem("Verify", entities: [
            MessageTextEntity(range: 0 ..< 6, type: .Bold)
        ])
        XCTAssertEqual(formattedItem[UTType.utf8PlainText.identifier] as? String, "Verify")
        XCTAssertNotNil(formattedItem[UTType.rtf.identifier])
        XCTAssertNotNil(formattedItem[telegramTextPasteboardType])
    }
}
