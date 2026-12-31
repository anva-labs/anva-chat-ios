import Foundation
import UIKit
import AsyncDisplayKit
import Display
import TelegramCore

public final class InstantPageMultiTextAdapter: ASDisplayNode, TextNodeProtocol {
    public struct Entry {
        public let item: InstantPageTextItem
        public let frameOrigin: CGPoint

        public init(item: InstantPageTextItem, frameOrigin: CGPoint) {
            self.item = item
            self.frameOrigin = frameOrigin
        }
    }

    private struct InternalEntry {
        let item: InstantPageTextItem
        let charOffset: Int
        let frameOrigin: CGPoint
    }

    private var entries: [InternalEntry]
    private var combinedString: NSAttributedString

    public init(entries: [Entry]) {
        let (internalEntries, combinedString) = InstantPageMultiTextAdapter.combine(entries)
        self.entries = internalEntries
        self.combinedString = combinedString
        super.init()
        self.isUserInteractionEnabled = false
    }

    /// Replaces the entries, for a relayout that moves the same text: a selection driven over this adapter keeps its
    /// range and re-measures it (`TextSelectionNode.updateLayout()`).
    public func update(entries: [Entry]) {
        (self.entries, self.combinedString) = InstantPageMultiTextAdapter.combine(entries)
    }

    private static func combine(_ entries: [Entry]) -> ([InternalEntry], NSAttributedString) {
        let separator = NSAttributedString(string: "\n\n")
        let combined = NSMutableAttributedString()
        var internalEntries: [InternalEntry] = []
        for (index, entry) in entries.enumerated() {
            let charOffset = combined.length
            internalEntries.append(InternalEntry(item: entry.item, charOffset: charOffset, frameOrigin: entry.frameOrigin))
            combined.append(entry.item.attributedString)
            if index != entries.count - 1 {
                combined.append(separator)
            }
        }
        // `currentText` is what Copy / Translate / Share / Look Up receive for a selection, so the
        // inline-attachment placeholder (`U+FFFC`) must not reach them as a literal object-replacement
        // box. Substituting a space is safe for every consumer because it is length-preserving in
        // UTF-16 — the offsets `attributesAtPoint` and `textRangeRects(in:)` hand out stay valid.
        combined.replaceOccurrences(ofPlaceholder: instantPageInlineAttachmentPlaceholder, with: " ")
        return (internalEntries, combined)
    }

    public var currentText: NSAttributedString? {
        return self.combinedString
    }

    public func attributesAtPoint(_ point: CGPoint, orNearest: Bool) -> (Int, [NSAttributedString.Key: Any])? {
        for entry in self.entries {
            let localPoint = CGPoint(x: point.x - entry.frameOrigin.x, y: point.y - entry.frameOrigin.y)
            if let (localIndex, attrs) = entry.item.attributesAtPoint(localPoint, orNearest: false) {
                return (entry.charOffset + localIndex, attrs)
            }
        }
        guard orNearest, !self.entries.isEmpty else {
            return nil
        }
        var nearestEntry = self.entries[0]
        var nearestDistance = CGFloat.greatestFiniteMagnitude
        for entry in self.entries {
            let frame = CGRect(origin: entry.frameOrigin, size: entry.item.frame.size)
            let distance: CGFloat
            if point.y < frame.minY {
                distance = frame.minY - point.y
            } else if point.y > frame.maxY {
                distance = point.y - frame.maxY
            } else {
                distance = 0.0
            }
            if distance < nearestDistance {
                nearestDistance = distance
                nearestEntry = entry
            }
        }
        let localPoint = CGPoint(x: point.x - nearestEntry.frameOrigin.x, y: point.y - nearestEntry.frameOrigin.y)
        if let (localIndex, attrs) = nearestEntry.item.attributesAtPoint(localPoint, orNearest: true) {
            return (nearestEntry.charOffset + localIndex, attrs)
        }
        return nil
    }

    public func textRangeRects(in range: NSRange) -> (rects: [CGRect], start: TextRangeRectEdge, end: TextRangeRectEdge)? {
        var allRects: [CGRect] = []
        var startEdge: TextRangeRectEdge?
        var endEdge: TextRangeRectEdge?
        for entry in self.entries {
            let itemLength = entry.item.attributedString.length
            let entryRange = NSRange(location: entry.charOffset, length: itemLength)
            let intersection = NSIntersectionRange(range, entryRange)
            if intersection.length == 0 {
                continue
            }
            let localRange = NSRange(location: intersection.location - entry.charOffset, length: intersection.length)
            guard let result = entry.item.textRangeRects(in: localRange) else {
                continue
            }
            for rect in result.rects {
                allRects.append(rect.offsetBy(dx: entry.frameOrigin.x, dy: entry.frameOrigin.y))
            }
            let translatedStart = TextRangeRectEdge(x: result.start.x + entry.frameOrigin.x, y: result.start.y + entry.frameOrigin.y, height: result.start.height)
            let translatedEnd = TextRangeRectEdge(x: result.end.x + entry.frameOrigin.x, y: result.end.y + entry.frameOrigin.y, height: result.end.height)
            if startEdge == nil {
                startEdge = translatedStart
            }
            endEdge = translatedEnd
        }
        guard !allRects.isEmpty, let start = startEdge, let end = endEdge else {
            return nil
        }
        return (allRects, start, end)
    }

    /// Every stamped run (`InstantPageQuoteLeafAttribute`) a selection of the combined text touches,
    /// as the node it shows and the flat range of that node the selection covers. A run of an atom
    /// counts whole. In display order, which is not document order (a table's spanning cell is laid
    /// out after its last row's cells): `richQuoteSelectionBoundaries` orders them.
    ///
    /// V2 lays one node's string into exactly one text item (`layoutTextItem`), so a run never spans
    /// two entries; `longestEffectiveRange` recovers a run's full extent when another attribute splits it.
    public func richQuoteRuns(for range: NSRange) -> [(id: InstantPageTextNodeId, range: Range<Int>)] {
        var result: [(id: InstantPageTextNodeId, range: Range<Int>)] = []
        for entry in self.entries {
            let string = entry.item.attributedString
            let intersection = NSIntersectionRange(range, NSRange(location: entry.charOffset, length: string.length))
            if intersection.length == 0 {
                continue
            }
            let localRange = NSRange(location: intersection.location - entry.charOffset, length: intersection.length)
            string.enumerateAttribute(InstantPageQuoteLeafAttribute, in: localRange, options: []) { value, runRange, _ in
                guard let leaf = value as? InstantPageQuoteLeaf else {
                    return
                }
                var leafRange = NSRange()
                let _ = string.attribute(InstantPageQuoteLeafAttribute, at: runRange.location, longestEffectiveRange: &leafRange, in: NSRange(location: 0, length: string.length))
                let lower: Int
                let upper: Int
                if leaf.isAtomic {
                    lower = leaf.flatStart
                    upper = leaf.flatStart + leaf.flatLength
                } else {
                    lower = leaf.flatStart + min(leaf.flatLength, runRange.location - leafRange.location)
                    upper = leaf.flatStart + min(leaf.flatLength, runRange.location + runRange.length - leafRange.location)
                }
                result.append((id: leaf.node, range: lower ..< max(lower, upper)))
            }
        }
        return result
    }

    /// The combined-text ranges showing the given flat range of each node, adjacent runs joined: a
    /// highlight measures each range on its own and takes one rect per line (`LinkHighlightingNode`
    /// reads consecutive rects as consecutive lines), so a range per run split a line of an emoji and
    /// bold text into the emoji's top half and the text's bottom half.
    public func ranges(showing nodeRanges: [(id: InstantPageTextNodeId, range: Range<Int>)]) -> [NSRange] {
        var result: [NSRange] = []
        func append(_ range: NSRange) {
            if let last = result.last, last.location + last.length == range.location {
                result[result.count - 1].length += range.length
            } else {
                result.append(range)
            }
        }
        for entry in self.entries {
            let string = entry.item.attributedString
            string.enumerateAttribute(InstantPageQuoteLeafAttribute, in: NSRange(location: 0, length: string.length), options: []) { value, runRange, _ in
                guard let leaf = value as? InstantPageQuoteLeaf, let quoted = nodeRanges.first(where: { $0.id == leaf.node })?.range else {
                    return
                }
                let leafLower = leaf.flatStart
                let leafUpper = leaf.flatStart + leaf.flatLength
                if leaf.isAtomic {
                    let overlaps = leafLower == leafUpper ? (quoted.lowerBound < leafLower && leafLower < quoted.upperBound) : (leafLower < quoted.upperBound && leafUpper > quoted.lowerBound)
                    if overlaps {
                        append(NSRange(location: entry.charOffset + runRange.location, length: runRange.length))
                    }
                    return
                }
                let lower = max(leafLower, quoted.lowerBound)
                let upper = min(leafUpper, quoted.upperBound)
                if lower < upper {
                    append(NSRange(location: entry.charOffset + runRange.location + (lower - leafLower), length: upper - lower))
                }
            }
        }
        return result
    }
}

private extension NSMutableAttributedString {
    /// Swaps every occurrence of a ONE-character placeholder for another one-character string, keeping
    /// each occurrence's attributes (`replaceCharacters(in:with:)` inherits them from the first replaced
    /// character) and, because both sides are one UTF-16 unit, every offset into the string.
    func replaceOccurrences(ofPlaceholder placeholder: String, with replacement: String) {
        guard placeholder.utf16.count == 1, replacement.utf16.count == 1 else {
            assertionFailure("both sides must be one UTF-16 unit or offsets shift")
            return
        }
        var searchRange = NSRange(location: 0, length: self.length)
        while true {
            let found = (self.string as NSString).range(of: placeholder, options: [], range: searchRange)
            guard found.location != NSNotFound else {
                return
            }
            self.replaceCharacters(in: found, with: replacement)
            let next = found.upperBound
            searchRange = NSRange(location: next, length: self.length - next)
        }
    }
}
