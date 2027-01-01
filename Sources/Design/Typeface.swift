import SwiftUI

enum TextSize: CGFloat {
    case micro = 9
    case note = 11
    case label = 12
    case lead = 14
    case title = 18
    case display = 40
}

enum TextWeight: String {
    case regular = "Regular"
    case medium = "Medium"
    case semibold = "SemiBold"

    fileprivate var systemWeight: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        }
    }
}

enum TextFace: String {
    case sans = "Pretendard"
    case mono = "JetBrainsMono"

    func font(_ size: CGFloat, _ weight: TextWeight) -> Font {
        let name = "\(rawValue)-\(weight.rawValue)"
        guard NSFont(name: name, size: size) != nil else {
            return .system(size: size, weight: weight.systemWeight, design: self == .mono ? .monospaced : .default)
        }
        return .custom(name, fixedSize: size)
    }
}

extension View {
    func text(_ size: TextSize, _ weight: TextWeight = .regular, _ face: TextFace = .sans) -> some View {
        font(face.font(size.rawValue, weight)).monospacedDigit()
    }

    func paragraph() -> some View {
        lineSpacing(3).fixedSize(horizontal: false, vertical: true)
    }
}
