import XCTest
import UIKit
import TelegramCore
import TextFormat
@testable import InstantPageUI

final class InstantPageSelectionMarkdownTests: XCTestCase {
    private let bodyFont = UIFont.systemFont(ofSize: 17.0)
    private let boldFont = UIFont.boldSystemFont(ofSize: 17.0)
    private let italicFont = UIFont.italicSystemFont(ofSize: 17.0)
    private let monoFont = UIFont.monospacedSystemFont(ofSize: 15.0, weight: .regular)

    private func makeTextItem(
        _ attributed: NSAttributedString,
        context: InstantPageMarkdownBlockContext? = nil,
        y: CGFloat = 0.0
    ) -> InstantPageTextItem {
        let (item, _, _) = layoutTextItemWithString(
            attributed,
            boundingWidth: 320.0,
            offset: CGPoint(x: 0.0, y: y)
        )
        let textItem = item!
        textItem.markdownContext = context
        return textItem
    }

    private func makeHighlightedBashCodeItem(
        text: String,
        language: String? = "bash",
        quoteDepth: Int = 0,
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
        if let language, !entities.isEmpty {
            let cache = CachedMessageSyntaxHighlight(values: [
                CachedMessageSyntaxHighlight.Spec(language: language.lowercased(), text: text): MessageSyntaxHighlight(entities: entities)
            ])
            applyInstantPageSyntaxHighlight(to: attributed, language: language, cache: cache)
        }
        return self.makeTextItem(
            attributed,
            context: InstantPageMarkdownBlockContext(kind: .code(language: language), quoteDepth: quoteDepth),
            y: y
        )
    }

    func testHighlightedCodeBlockSingleLineSelectionReturnsPlainText() {
        let code = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState \n# 油漆屏检测 Yes\npmset -g powerstate IODisplayWrangler | tail -1"
        let item = self.makeHighlightedBashCodeItem(
            text: code,
            highlights: [
                ("4", .systemPurple),
                ("|", .systemBrown),
                ("# 油漆屏检测 Yes", .systemGray),
            ]
        )
        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: item, frameOrigin: .zero)
        ])

        let firstLine = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState "
        let range = (adapter.currentText!.string as NSString).range(of: firstLine)
        XCTAssertEqual(adapter.markdownForRange(range), firstLine)
    }

    func testHighlightedCodeBlockMultiLineAndSpecialCharsReturnPlainText() {
        let code = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState\n# 油漆屏检测 Yes\necho `date` && foo_bar * baz"
        let item = self.makeHighlightedBashCodeItem(
            text: code,
            language: nil,
            highlights: []
        )
        // Manually apply per-token colour runs even without a language tag.
        let attributed = NSMutableAttributedString(attributedString: item.attributedString)
        let nsText = code as NSString
        attributed.addAttribute(.foregroundColor, value: UIColor.systemPurple, range: nsText.range(of: "4"))
        attributed.addAttribute(.foregroundColor, value: UIColor.systemBrown, range: nsText.range(of: "|"))
        attributed.addAttribute(.foregroundColor, value: UIColor.systemGray, range: nsText.range(of: "# 油漆屏检测 Yes"))
        let coloredItem = self.makeTextItem(attributed, context: InstantPageMarkdownBlockContext(kind: .code(language: nil)))

        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: coloredItem, frameOrigin: .zero)
        ])

        let selection = "-d 4 | grep AppleClamshellState\n# 油漆屏检测 Yes\necho `date` && foo_bar * baz"
        let range = (adapter.currentText!.string as NSString).range(of: selection)
        XCTAssertEqual(adapter.markdownForRange(range), selection)
    }

    func testQuotedCodeBlockSoloSelectionReturnsPlainText() {
        let code = "echo 4 | cat"
        let item = self.makeHighlightedBashCodeItem(
            text: code,
            language: "bash",
            quoteDepth: 1,
            highlights: [("4", .systemPurple), ("|", .systemBrown)]
        )
        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: item, frameOrigin: .zero)
        ])

        let range = NSRange(location: 0, length: (code as NSString).length)
        XCTAssertEqual(adapter.markdownForRange(range), code)
    }

    func testMixedSelectionParagraphAndHighlightedCodeBlockEmitsCleanFence() {
        let paragraphAttributed = NSMutableAttributedString()
        paragraphAttributed.append(NSAttributedString(string: "Verify", attributes: [.font: self.boldFont, .foregroundColor: UIColor.label]))
        paragraphAttributed.append(NSAttributedString(string: " with ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        paragraphAttributed.append(NSAttributedString(string: "ssh", attributes: [.font: self.monoFont, .foregroundColor: UIColor.label]))
        let paragraphItem = self.makeTextItem(paragraphAttributed, context: InstantPageMarkdownBlockContext(kind: .paragraph), y: 0.0)

        let code = "ioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState"
        let codeItem = self.makeHighlightedBashCodeItem(
            text: code,
            language: "bash",
            highlights: [("4", .systemPurple), ("|", .systemBrown)],
            y: 40.0
        )

        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: paragraphItem, frameOrigin: .zero),
            InstantPageMultiTextAdapter.Entry(item: codeItem, frameOrigin: CGPoint(x: 0.0, y: 40.0)),
        ])

        let fullRange = NSRange(location: 0, length: adapter.currentText!.length)
        XCTAssertEqual(
            adapter.markdownForRange(fullRange),
            "**Verify** with `ssh`\n\n```bash\nioreg -r -k AppleClamshellState -d 4 | grep AppleClamshellState\n```"
        )
    }

    func testMixedSelectionBlockquoteAndQuotedCodeBlockEmitsQuotedCleanFence() {
        let quoteText = NSAttributedString(string: "Note", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label])
        let quoteItem = self.makeTextItem(quoteText, context: InstantPageMarkdownBlockContext(kind: .paragraph, quoteDepth: 1), y: 0.0)

        let code = "echo 4 | cat"
        let codeItem = self.makeHighlightedBashCodeItem(
            text: code,
            language: "bash",
            quoteDepth: 1,
            highlights: [("4", .systemPurple), ("|", .systemBrown)],
            y: 40.0
        )

        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: quoteItem, frameOrigin: .zero),
            InstantPageMultiTextAdapter.Entry(item: codeItem, frameOrigin: CGPoint(x: 0.0, y: 40.0)),
        ])

        let fullRange = NSRange(location: 0, length: adapter.currentText!.length)
        XCTAssertEqual(
            adapter.markdownForRange(fullRange),
            "> Note\n> ```bash\n> echo 4 | cat\n> ```"
        )
    }

    func testSelectionSpanningCodeBlockAndSeparatorOnlyReturnsPlainText() {
        let code = "pmset -g powerstate | tail -1"
        let codeItem = self.makeHighlightedBashCodeItem(
            text: code,
            language: "bash",
            highlights: [("|", .systemBrown), ("-1", .systemPurple)],
            y: 0.0
        )
        let afterItem = self.makeTextItem(
            NSAttributedString(string: "After text", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]),
            context: InstantPageMarkdownBlockContext(kind: .paragraph),
            y: 40.0
        )

        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: codeItem, frameOrigin: .zero),
            InstantPageMultiTextAdapter.Entry(item: afterItem, frameOrigin: CGPoint(x: 0.0, y: 40.0)),
        ])

        // Cover the entire code block plus the inter-entry "\n\n" separator, stopping before "After text".
        let range = NSRange(location: 0, length: (code as NSString).length + 2)
        XCTAssertEqual(adapter.markdownForRange(range), code)
    }

    func testInlineCodeCoalescesSplitRunsAndPreservesRichTextMarkdown() {
        let node = InstantPageTextNodeId(blockPath: [0], part: .text)
        let attributed = NSMutableAttributedString()
        attributed.append(NSAttributedString(string: "Run ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
        // Simulate an inline code span split across two attribute runs (e.g. quote leaf or colour).
        attributed.append(NSAttributedString(string: "displaysleep ", attributes: [
            .font: self.monoFont,
            .foregroundColor: UIColor.label,
            InstantPageQuoteLeafAttribute: InstantPageQuoteLeaf(node: node, flatStart: 4, flatLength: 13, isAtomic: false),
        ]))
        attributed.append(NSAttributedString(string: "2", attributes: [
            .font: self.monoFont,
            .foregroundColor: UIColor.systemPurple,
            InstantPageQuoteLeafAttribute: InstantPageQuoteLeaf(node: node, flatStart: 17, flatLength: 1, isAtomic: false),
        ]))
        attributed.append(NSAttributedString(string: " and ", attributes: [.font: self.bodyFont, .foregroundColor: UIColor.label]))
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

        let item = self.makeTextItem(attributed, context: InstantPageMarkdownBlockContext(kind: .paragraph))
        let adapter = InstantPageMultiTextAdapter(entries: [
            InstantPageMultiTextAdapter.Entry(item: item, frameOrigin: .zero)
        ])

        let fullRange = NSRange(location: 0, length: adapter.currentText!.length)
        XCTAssertEqual(
            adapter.markdownForRange(fullRange),
            "Run `displaysleep 2` and **bold** *italic* ~~strike~~ [docs](https://example.com)"
        )
    }
}
