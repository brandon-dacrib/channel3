import SwiftUI

/// Shared UI colors from Scripts/make-brand-art.swift and channel3.games.
/// Status colors (success, warning, destructive actions) retain their meanings.
enum BrandPalette {
    static let accent = color(0x4C8BF5)
    static let accentDeep = color(0x1E4FB8)
    static let highlight = color(0xBFE4FF)
    static let groundTop = color(0x121A2B)
    static let groundBottom = color(0x04060B)
    static let glow = color(0x2B7CF0)

    static var background: LinearGradient {
        LinearGradient(colors: [groundTop, groundBottom],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accentDeep],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func color(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}
