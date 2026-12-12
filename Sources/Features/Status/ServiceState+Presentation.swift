import Foundation

extension MultitouchAvailability {
    var localizedTitle: String {
        switch self {
        case .unknown:
            String(localized: "확인 전")
        case .available:
            String(localized: "사용 가능")
        case .frameworkUnavailable:
            String(localized: "이 버전의 macOS 에서 트랙패드 입력을 읽을 수 없습니다.")
        case .noTrackpad:
            String(localized: "연결된 트랙패드가 없습니다.")
        case .framesNotReceived:
            String(localized: "트랙패드를 쓰고 있는데 터치 입력이 들어오지 않습니다. 시스템 설정 > 개인정보 보호 및 보안 > 입력 모니터링에서 FourGesture 를 허용하면 해결될 수 있습니다.")
        }
    }
}

extension LaunchAtLoginState {
    var localizedTitle: String {
        switch self {
        case .enabled:
            String(localized: "로그인할 때 FourGesture 를 엽니다.")
        case .requiresApproval:
            String(localized: "시스템 설정의 로그인 항목에서 승인이 필요합니다.")
        case .notRegistered:
            String(localized: "로그인할 때 열지 않습니다.")
        case .notFound:
            String(localized: "응용 프로그램 폴더에 설치한 FourGesture 에서 켤 수 있습니다.")
        }
    }
}

extension SystemTrackpadGesture {
    var localizedTitle: String {
        switch self {
        case .tapToClick:
            String(localized: "탭하여 클릭하기")
        case .secondaryClick:
            String(localized: "보조 클릭")
        case .threeFingerTapLookUp:
            String(localized: "찾아보기 및 데이터 탐지기 (세 손가락으로 탭하기)")
        case .threeFingerDrag:
            String(localized: "세 손가락으로 드래그하기")
        case .threeFingerHorizontalSwipe:
            String(localized: "전체 화면 앱 간 쓸어넘기기 (세 손가락)")
        case .threeFingerVerticalSwipe:
            String(localized: "Mission Control 과 앱 Exposé (세 손가락)")
        case .fourFingerHorizontalSwipe:
            String(localized: "전체 화면 앱 간 쓸어넘기기 (네 손가락)")
        case .fourFingerVerticalSwipe:
            String(localized: "Mission Control 과 앱 Exposé (네 손가락)")
        case .fourFingerPinch:
            String(localized: "앱 (엄지와 세 손가락으로 오므리기)")
        case .fiveFingerPinch:
            String(localized: "데스크탑 보기 (엄지와 세 손가락으로 펼치기)")
        case .twoFingerRightEdgeSwipe:
            String(localized: "알림 센터 (오른쪽 가장자리에서 두 손가락으로 쓸기)")
        case .twoFingerDoubleTapSmartZoom:
            String(localized: "스마트 확대/축소 (두 손가락으로 이중 탭하기)")
        }
    }
}
