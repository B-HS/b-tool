import Foundation
import GestureCore

extension BuiltInAction {
    var localizedTitle: String {
        switch self {
        case .previousTab: String(localized: "이전 탭")
        case .nextTab: String(localized: "다음 탭")
        case .newTab: String(localized: "새 탭")
        case .openLinkInNewTab: String(localized: "새 탭에서 링크 열기")
        case .closeTab: String(localized: "닫기 / 탭 닫기")
        case .reopenClosedTab: String(localized: "최근 닫은 탭 열기")
        case .selectTabAboveCursor: String(localized: "커서 위의 탭 선택")
        case .refresh: String(localized: "새로고침")
        case .quit: String(localized: "종료")
        case .hide: String(localized: "가리기")
        case .new: String(localized: "새로 만들기")
        case .open: String(localized: "열기")
        case .save: String(localized: "저장")
        case .copy: String(localized: "복사하기")
        case .paste: String(localized: "붙여넣기")
        case .fullScreen: String(localized: "전체 화면")
        case .minimize: String(localized: "최소화")
        case .zoom: String(localized: "확대/축소")
        case .maximize, .maximizeLeft, .maximizeRight, .maximizeTop, .maximizeBottom, .maximizeCenter, .quarterTopLeft,
             .quarterTopRight, .quarterBottomLeft, .quarterBottomRight, .almostMaximize, .maximizeHeight, .enlargeWindow,
             .shrinkWindow, .centerWindow, .moveToNextDisplay, .moveToPreviousDisplay:
            windowPlacement.map { String(localized: $0.title) } ?? rawValue
        case .unmaximize: String(localized: WindowArrangement.restoreTitle)
        case .showDesktop: String(localized: "데스크탑 보기")
        case .missionControl: String(localized: "Mission Control")
        case .launchpad: String(localized: "앱")
        case .applicationWindows: String(localized: "앱 윈도우")
        case .applicationSwitcher: String(localized: "앱 전환기")
        case .scrollToTop: String(localized: "맨 위로 스크롤")
        case .scrollToBottom: String(localized: "맨 아래로 스크롤")
        case .leftClick: String(localized: "왼쪽 클릭")
        case .middleClick: String(localized: "가운데 클릭")
        case .rightClick: String(localized: "오른쪽 클릭")
        case .playPause: String(localized: "재생/일시 정지")
        case .nextTrack: String(localized: "다음 곡")
        case .previousTrack: String(localized: "이전 곡")
        case .volumeUp: String(localized: "음량 높이기")
        case .volumeDown: String(localized: "음량 낮추기")
        case .brightnessUp: String(localized: "밝기 높이기")
        case .brightnessDown: String(localized: "밝기 낮추기")
        case .launchBrowser: String(localized: "브라우저 실행")
        case .launchFinder: String(localized: "Finder 실행")
        case .moveResize: String(localized: "창 이동 / 크기 조절")
        case .autoScroll: String(localized: "자동 스크롤")
        }
    }
}

extension BuiltInActionCategory {
    var localizedTitle: String {
        switch self {
        case .tab: String(localized: "탭과 앱")
        case .editing: String(localized: "편집")
        case .window: String(localized: "윈도우")
        case .system: String(localized: "시스템")
        case .scroll: String(localized: "스크롤")
        case .mouse: String(localized: "마우스")
        case .media: String(localized: "미디어")
        case .launch: String(localized: "실행")
        case .mode: String(localized: "모드")
        }
    }
}

extension GestureAction {
    var localizedTitle: String {
        switch self {
        case .none:
            String(localized: "동작 안 함")
        case .builtIn(let action):
            action.localizedTitle
        case .keyboardShortcut(let shortcut):
            String(localized: "단축키 \(shortcut.displayString)")
        case .launchApplication(let application):
            String(localized: "\(application.displayName) 실행")
        case .openFile(let path):
            String(localized: "“\(URL(filePath: path).lastPathComponent)” 열기")
        case .openURL(let address):
            String(localized: "웹사이트 \(address)")
        }
    }
}
