import Foundation

public struct ColorPreset: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let hex: String

    public init(id: String, name: String, hex: String) {
        self.id = id
        self.name = name
        self.hex = hex
    }

    public static let defaults: [ColorPreset] = [
        ColorPreset(id: "slate", name: "Slate", hex: "#64748B"),
        ColorPreset(id: "blue", name: "Blue", hex: "#3B82F6"),
        ColorPreset(id: "indigo", name: "Indigo", hex: "#6366F1"),
        ColorPreset(id: "purple", name: "Purple", hex: "#8B5CF6"),
        ColorPreset(id: "teal", name: "Teal", hex: "#14B8A6"),
        ColorPreset(id: "green", name: "Green", hex: "#22C55E"),
        ColorPreset(id: "amber", name: "Amber", hex: "#F59E0B"),
        ColorPreset(id: "coral", name: "Coral", hex: "#EF4444")
    ]
}

public enum HexColorParser {
    public static func normalize(_ hex: String) -> String {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()
        guard cleaned.count == 6, UInt32(cleaned, radix: 16) != nil else {
            return "#64748B"
        }
        return "#\(cleaned)"
    }

    public static func rgb(_ hex: String) -> (red: Double, green: Double, blue: Double) {
        let normalized = normalize(hex)
        let digits = String(normalized.dropFirst())
        let value = UInt32(digits, radix: 16) ?? 0x64748B
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (r, g, b)
    }

    public static func hex(red: Double, green: Double, blue: Double) -> String {
        let r = max(0, min(255, Int((red * 255.0).rounded())))
        let g = max(0, min(255, Int((green * 255.0).rounded())))
        let b = max(0, min(255, Int((blue * 255.0).rounded())))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
