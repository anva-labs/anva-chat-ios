import Foundation

// Capture the opposite boundary once. Crossing it swaps the visible handles,
// but the same boundary stays fixed until the next gesture.
struct SelectionDrag {
    enum Knob {
        case left
        case right
    }

    let anchor: Int

    init(range: NSRange, knob: Knob) {
        self.anchor = knob == .left ? range.upperBound : range.lowerBound
    }

    func range(at index: Int) -> NSRange? {
        // Keep the last nonempty selection so both handles remain available.
        guard index != self.anchor else {
            return nil
        }
        return NSRange(location: min(index, self.anchor), length: abs(index - self.anchor))
    }
}
