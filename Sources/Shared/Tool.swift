import Foundation

enum Tool: String, CaseIterable, Identifiable {
    case sound
    case gestures
    case switcher
    case arrange
    case cursor
    case usage
    case display
    case lock
    case corners

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .sound: "소리"
        case .gestures: "트랙패드 제스처"
        case .switcher: "창 전환"
        case .arrange: "창 배치"
        case .cursor: "커서 찾기"
        case .usage: "AI 사용량"
        case .display: "화면 회전"
        case .lock: "화면 잠금"
        case .corners: "창 모서리"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .sound: "소수점까지 볼륨을 맞추고, 프리셋과 앱별 볼륨을 씁니다."
        case .gestures: "트랙패드 제스처로 탭, 창, 앱을 다룹니다."
        case .switcher: "창을 미리 보며 단축키로 전환합니다."
        case .arrange: "단축키로 앞에 있는 창을 절반, 모서리, 가운데에 맞춥니다."
        case .cursor: "단축키를 누르는 동안 커서 주변만 밝게 보입니다."
        case .usage: "Dock 옆에서 AI 서비스 사용량을 봅니다."
        case .display: "내장 화면과 외장 화면의 방향을 바꿉니다."
        case .lock: "작업은 계속 돌리면서 화면만 잠급니다."
        case .corners: "모든 앱 창의 모서리를 직각으로 바꾸거나 되돌립니다."
        }
    }

    var symbol: String {
        switch self {
        case .sound: "speaker.wave.2"
        case .gestures: "hand.tap"
        case .switcher: "macwindow.on.rectangle"
        case .arrange: "rectangle.split.2x1"
        case .cursor: "scope"
        case .usage: "chart.bar.xaxis"
        case .display: "rectangle.landscape.rotate"
        case .lock: "lock"
        case .corners: "square.dashed"
        }
    }

    var hasSwitch: Bool {
        self != .corners
    }
}
