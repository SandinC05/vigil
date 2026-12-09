import SwiftUI

/// A pixel-art alien glyph in the 8-bit arcade tradition — original
/// artwork, not a reproduction of any trademarked sprite.
///
/// Rendered via `Canvas` as an 11×8 grid of square pixels so it stays
/// perfectly crisp at any size (no bitmap scaling, no anti-aliasing).
/// Two alternating frames give it the classic "walking" animation at
/// arcade cadence (~450 ms per step).
struct InvaderGlyph: View {
    var color: Color = .white
    var animated: Bool = true

    @State private var frameIndex: Int = 0

    /// Two-frame walk cycle. Same silhouette, legs alternate between the
    /// upper and lower step position. Grid is 11 columns × 8 rows.
    static let frames: [[String]] = [
        [
            "   #####   ",
            "  #######  ",
            " ######### ",
            "### ### ###",
            "###########",
            " ## ### ## ",
            "#  #   #  #",
            "   # # #   ",
        ],
        [
            "   #####   ",
            "  #######  ",
            " ######### ",
            "### ### ###",
            "###########",
            " ## ### ## ",
            " # #   # # ",
            "#  # # #  #",
        ],
    ]

    var body: some View {
        Canvas { ctx, size in
            let pattern = Self.frames[frameIndex]
            let rows = pattern.count
            let cols = pattern.first?.count ?? 0

            // Compute a cell size that fits the whole glyph in the
            // available rect, keeping the grid square and centered.
            let cellSize = floor(min(
                size.width / CGFloat(cols),
                size.height / CGFloat(rows)
            ))
            let drawW = cellSize * CGFloat(cols)
            let drawH = cellSize * CGFloat(rows)
            let offsetX = (size.width - drawW) / 2
            let offsetY = (size.height - drawH) / 2

            for (rowIdx, row) in pattern.enumerated() {
                for (colIdx, char) in row.enumerated() {
                    guard char == "#" else { continue }
                    let cell = CGRect(
                        x: offsetX + CGFloat(colIdx) * cellSize,
                        y: offsetY + CGFloat(rowIdx) * cellSize,
                        width: cellSize,
                        height: cellSize
                    )
                    ctx.fill(Path(cell), with: .color(color))
                }
            }
        }
        .task {
            guard animated else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 450_000_000)
                // No withAnimation — we want a hard arcade step, not
                // a crossfade between frames.
                frameIndex = (frameIndex + 1) % Self.frames.count
            }
        }
    }
}
