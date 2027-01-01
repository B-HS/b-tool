import SwiftUI

enum ButtonLook {
    case strong
    case outline
    case ghost
    case destructive

    fileprivate func fill(isHovered: Bool) -> Tone {
        switch self {
        case .strong: .strong.faded(isHovered ? 0.9 : 1)
        case .outline, .ghost: isHovered ? .muted.faded(0.6) : .clear
        case .destructive: .destructive.faded(isHovered ? 0.22 : 0.15)
        }
    }

    fileprivate var ink: Tone {
        switch self {
        case .strong: .onStrong
        case .outline, .ghost: .ink
        case .destructive: .destructive
        }
    }

    fileprivate var frame: Tone {
        switch self {
        case .outline: .border
        case .destructive: .destructive.faded(0.35)
        case .strong, .ghost: .clear
        }
    }
}

enum ButtonSize {
    case xs
    case sm
    case md

    var height: CGFloat {
        switch self {
        case .xs: 24
        case .sm: 28
        case .md: 32
        }
    }

    fileprivate var padding: CGFloat {
        switch self {
        case .xs: 8
        case .sm: 10
        case .md: 12
        }
    }
}

struct BoxButtonStyle: ButtonStyle {
    var look = ButtonLook.outline
    var size = ButtonSize.sm
    var isWide = false
    var isSquare = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radius)
        Hovering { isHovered in
            configuration.label
                .text(size == .md ? .label : .note, .medium)
                .lineLimit(1)
                .foregroundStyle(look.ink)
                .padding(.horizontal, isSquare ? 0 : size.padding)
                .frame(minWidth: isSquare ? size.height : nil, maxWidth: isWide ? .infinity : nil)
                .frame(height: size.height)
                .background(look.fill(isHovered: isHovered && isEnabled), in: shape)
                .overlay { shape.strokeBorder(look.frame) }
                .contentShape(.rect)
                .offset(y: configuration.isPressed ? 1 : 0)
                .opacity(isEnabled ? 1 : Metric.disabledOpacity)
        }
    }
}

extension ButtonStyle where Self == BoxButtonStyle {
    static func box(_ look: ButtonLook = .outline, size: ButtonSize = .sm, isWide: Bool = false) -> BoxButtonStyle {
        BoxButtonStyle(look: look, size: size, isWide: isWide)
    }
}

struct IconButton: View {
    let label: LocalizedStringResource
    let symbol: String
    var size = ButtonSize.sm
    var look = ButtonLook.ghost
    let action: () -> Void

    init(
        _ label: LocalizedStringResource,
        symbol: String,
        size: ButtonSize = .sm,
        look: ButtonLook = .ghost,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.symbol = symbol
        self.size = size
        self.look = look
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
        }
        .buttonStyle(BoxButtonStyle(look: look, size: size, isSquare: true))
        .accessibilityLabel(Text(label))
        .help(Text(label))
    }
}

struct BarButton: View {
    let label: LocalizedStringResource
    let symbol: String
    let action: () -> Void

    init(_ label: LocalizedStringResource, symbol: String, action: @escaping () -> Void) {
        self.label = label
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        HStack(spacing: 0) {
            Hairline(isVertical: true)
            Button(action: action) {
                Hovering { isHovered in
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(isHovered ? .ink : .mutedInk)
                        .frame(width: Metric.header)
                        .frame(maxHeight: .infinity)
                        .background(isHovered ? Tone.muted.faded(0.6) : .clear)
                        .contentShape(.rect)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(label))
            .help(Text(label))
        }
    }
}
