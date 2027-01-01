import SwiftUI

enum NoticeKind {
    case info
    case warning
    case failure
    case success

    var tone: Tone {
        switch self {
        case .info: .info
        case .warning: .warning
        case .failure: .destructive
        case .success: .success
        }
    }

    var symbol: String {
        switch self {
        case .info: "info.circle"
        case .warning: "exclamationmark.triangle"
        case .failure: "xmark.octagon"
        case .success: "checkmark.circle"
        }
    }
}

struct Notice<Actions: View>: View {
    let kind: NoticeKind
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    @ViewBuilder let actions: () -> Actions

    init(
        _ kind: NoticeKind,
        _ title: LocalizedStringResource,
        detail: LocalizedStringResource? = nil,
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() }
    ) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: kind.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(kind.tone)
                    .accessibilityHidden(true)
                SettingsWords(title: title, hint: detail)
                actions()
            }
            .padding(.leading, Metric.side - Metric.accent)
            .padding(.trailing, Metric.side)
            .padding(.vertical, 10)
            .padding(.leading, Metric.accent)
            .background(alignment: .leading) { Rectangle().fill(kind.tone).frame(width: Metric.accent) }
            .background(.card)
            Hairline()
        }
        .accessibilityElement(children: .contain)
    }
}

struct StatusText: View {
    let kind: NoticeKind
    let text: LocalizedStringResource

    init(_ kind: NoticeKind, _ text: LocalizedStringResource) {
        self.kind = kind
        self.text = text
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: kind.symbol).font(.system(size: 11, weight: .medium)).foregroundStyle(kind.tone)
            Text(text).text(.note, .medium).foregroundStyle(.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

struct KeyCaps: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: TextSize.note.rawValue, weight: .medium))
            .foregroundStyle(.mutedInk)
            .padding(.horizontal, 6)
            .frame(minWidth: 24)
            .frame(height: 20)
            .overlay { RoundedRectangle(cornerRadius: Metric.radius).strokeBorder(.border) }
    }
}

struct EmptyState<Actions: View>: View {
    let symbol: String
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    @ViewBuilder let actions: () -> Actions

    init(
        symbol: String,
        _ title: LocalizedStringResource,
        detail: LocalizedStringResource,
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() }
    ) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(.mutedInk).accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(title).text(.label, .semibold).foregroundStyle(.ink)
                Text(detail).text(.note).foregroundStyle(.mutedInk).paragraph().multilineTextAlignment(.center)
            }
            actions()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

struct DialogFrame<Content: View, Footer: View>: View {
    let title: LocalizedStringResource
    let width: CGFloat
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    init(
        _ title: LocalizedStringResource,
        width: CGFloat,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder footer: @escaping () -> Footer
    ) {
        self.title = title
        self.width = width
        self.content = content
        self.footer = footer
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .text(.lead, .semibold)
                .foregroundStyle(.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .frame(height: Metric.header)
                .accessibilityAddTraits(.isHeader)
            Hairline()
            content()
            Hairline()
            HStack(spacing: Metric.gap) { footer() }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.muted.faded(0.35))
        }
        .frame(width: width)
        .background(.popover)
    }
}

struct ProgressLine: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.muted)
                Rectangle().fill(.ink).frame(width: proxy.size.width * fraction.clamped(to: 0...1))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}
