#!/usr/bin/env swift
//
//  generate-app-icon.swift
//  Vigil
//
//  Renders the Vigil app icon at every size macOS needs, writes each
//  PNG into Vigil/Assets.xcassets/AppIcon.appiconset, and emits a
//  matching Contents.json manifest.
//
//  Run once manually (`swift scripts/generate-app-icon.swift`) or after
//  you change the glyph / colors. xcodegen does NOT need to re-run.
//

import AppKit
import Foundation

// MARK: - Config

/// Destination directory relative to the repo root.
let iconsetPath = "Vigil/Assets.xcassets/AppIcon.appiconset"

/// Macos app icon slots Apple's build system expects. The tuple is
/// (size in points, scale factor, filename).
let slots: [(Int, Int, String)] = [
    (16,  1, "icon_16.png"),
    (16,  2, "icon_16@2x.png"),
    (32,  1, "icon_32.png"),
    (32,  2, "icon_32@2x.png"),
    (128, 1, "icon_128.png"),
    (128, 2, "icon_128@2x.png"),
    (256, 1, "icon_256.png"),
    (256, 2, "icon_256@2x.png"),
    (512, 1, "icon_512.png"),
    (512, 2, "icon_512@2x.png"),
]

// MARK: - Rendering

/// Draws the Vigil icon into a freshly allocated NSImage at
/// `pixelSize`-square pixel dimensions. Intentionally pixel-exact so
/// each slot is rendered crisp instead of being scaled.
func renderIcon(pixelSize: Int) -> NSImage {
    let size = CGFloat(pixelSize)
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    // ─── Background: dark gradient rounded square ─────────────────
    let cornerRadius = size * 0.225 // Apple Big Sur-style ~22.5%
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let bgPath = CGPath(
        roundedRect: rect,
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )

    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let gradient = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 0.06, green: 0.07, blue: 0.09, alpha: 1), // top
            CGColor(red: 0.13, green: 0.15, blue: 0.20, alpha: 1), // bottom
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: size),
        end: CGPoint(x: 0, y: 0),
        options: []
    )

    // Subtle inner top highlight — a horizontal band of low-opacity
    // white at the top. Mimics Apple's pro-app icon gloss.
    let highlight = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.08),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.00),
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        highlight,
        start: CGPoint(x: 0, y: size),
        end: CGPoint(x: 0, y: size * 0.55),
        options: []
    )

    ctx.restoreGState()

    // ─── Foreground: pixel invader glyph (same grid used in the
    //     SwiftUI InvaderGlyph in the Vigil panel) ─────────────────
    drawInvader(
        in: ctx,
        rect: CGRect(
            x: size * 0.18,
            y: size * 0.20,
            width: size * 0.64,
            height: size * 0.60
        ),
        color: CGColor(red: 0.90, green: 1.00, blue: 0.70, alpha: 1) // neon-green arcade tint
    )

    image.unlockFocus()
    return image
}

/// Draws the same 11×8 pixel invader grid used by the SwiftUI
/// `InvaderGlyph`. Only the first frame (legs-out) is rendered — the
/// icon is static, so no animation is needed here.
func drawInvader(
    in ctx: CGContext,
    rect: CGRect,
    color: CGColor
) {
    let pattern = [
        "   #####   ",
        "  #######  ",
        " ######### ",
        "### ### ###",
        "###########",
        " ## ### ## ",
        "#  #   #  #",
        "   # # #   ",
    ]

    let rows = pattern.count
    let cols = pattern[0].count
    let cellSize = floor(min(rect.width / CGFloat(cols), rect.height / CGFloat(rows)))
    let drawW = cellSize * CGFloat(cols)
    let drawH = cellSize * CGFloat(rows)
    let offsetX = rect.origin.x + (rect.width - drawW) / 2
    // Core Graphics uses a bottom-left origin, so we flip the row index
    // so the antennae row sits at the top of the visible glyph.
    let offsetY = rect.origin.y + (rect.height - drawH) / 2

    ctx.setFillColor(color)
    for (rowIdx, row) in pattern.enumerated() {
        let flippedRow = rows - 1 - rowIdx
        for (colIdx, char) in row.enumerated() {
            guard char == "#" else { continue }
            let cell = CGRect(
                x: offsetX + CGFloat(colIdx) * cellSize,
                y: offsetY + CGFloat(flippedRow) * cellSize,
                width: cellSize,
                height: cellSize
            )
            ctx.fill(cell)
        }
    }
}

/// Encodes an NSImage as PNG data at exact pixel dimensions.
func pngData(from image: NSImage, pixelSize: Int) -> Data? {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff)
    else { return nil }
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    return rep.representation(using: .png, properties: [:])
}

// MARK: - Write

let fm = FileManager.default
let cwd = fm.currentDirectoryPath
let outputDir = URL(fileURLWithPath: cwd).appendingPathComponent(iconsetPath)
try? fm.createDirectory(at: outputDir, withIntermediateDirectories: true)

var manifestImages: [[String: String]] = []

for (point, scale, filename) in slots {
    let pixelSize = point * scale
    let image = renderIcon(pixelSize: pixelSize)
    guard let data = pngData(from: image, pixelSize: pixelSize) else {
        FileHandle.standardError.write(
            "Failed to encode \(filename)\n".data(using: .utf8)!
        )
        continue
    }
    let file = outputDir.appendingPathComponent(filename)
    try data.write(to: file)

    manifestImages.append([
        "size": "\(point)x\(point)",
        "idiom": "mac",
        "filename": filename,
        "scale": "\(scale)x",
    ])
    print("✓ \(filename) (\(pixelSize)x\(pixelSize))")
}

// Write Contents.json
let manifest: [String: Any] = [
    "images": manifestImages,
    "info": [
        "version": 1,
        "author": "vigil-icon-gen",
    ],
]
if let jsonData = try? JSONSerialization.data(
    withJSONObject: manifest,
    options: [.prettyPrinted, .sortedKeys]
) {
    try? jsonData.write(to: outputDir.appendingPathComponent("Contents.json"))
    print("✓ Contents.json")
}

print("\nDone. Icon set written to \(outputDir.path)")
