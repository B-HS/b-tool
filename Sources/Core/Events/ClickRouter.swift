import Foundation
import GestureCore

enum ButtonTransition: Hashable, Sendable {
    case down
    case dragged
    case up
}

struct ClickRewrite: Hashable, Sendable {
    var button: MouseButton
    var transition: ButtonTransition
    var addsCommand: Bool
}

enum ClickRoute: Hashable, Sendable {
    case pass
    case drop
    case rewrite(ClickRewrite)
}

struct ClickRouter: Sendable {
    private var decisions: [MouseButton: ClickDecision] = [:]

    var isConvertingToMiddleClick: Bool {
        decisions.values.contains(.convert(.middle))
    }

    var pendingButtons: Set<MouseButton> {
        Set(decisions.keys)
    }

    mutating func buttonDown(_ button: MouseButton, decision: ClickDecision) -> ClickRoute {
        decisions[button] = decision
        return Self.route(for: decision, transition: .down)
    }

    func buttonDragged(_ button: MouseButton) -> ClickRoute {
        Self.route(for: decisions[button] ?? .pass, transition: .dragged)
    }

    mutating func buttonUp(_ button: MouseButton) -> ClickRoute {
        Self.route(for: decisions.removeValue(forKey: button) ?? .pass, transition: .up)
    }

    mutating func forget(_ button: MouseButton) {
        decisions[button] = nil
    }

    private static func route(for decision: ClickDecision, transition: ButtonTransition) -> ClickRoute {
        switch decision {
        case .pass:
            .pass
        case .suppress:
            .drop
        case .convert(let conversion):
            .rewrite(ClickRewrite(
                button: conversion.button,
                transition: transition,
                addsCommand: conversion == .commandLeft
            ))
        }
    }
}

extension ClickConversion {
    var button: MouseButton {
        switch self {
        case .left, .commandLeft:
            .left
        case .middle:
            .other
        case .right:
            .right
        }
    }
}
