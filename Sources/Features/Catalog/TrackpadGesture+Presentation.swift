import Foundation
import GestureCore

extension TrackpadGesture: BindingEditorGesture {
    static var editorSections: [BindingEditorSection<TrackpadGesture>] {
        TrackpadGestureFamily.allCases.map { family in
            BindingEditorSection(title: family.localizedTitle, gestures: allCases.filter { $0.family == family })
        }
    }

    var displayName: String {
        switch self {
        case .oneFixLeftTap: "One-Fix Left-Tap"
        case .oneFixRightTap: "One-Fix Right-Tap"
        case .oneFixOneSlide: "One-Fix One-Slide"
        case .oneFixTwoSlideUp: "One-Fix Two-Slide-Up"
        case .oneFixTwoSlideDown: "One-Fix Two-Slide-Down"
        case .oneFixPressTwoSlideUp: "One-Fix-Press Two-Slide-Up"
        case .oneFixPressTwoSlideDown: "One-Fix-Press Two-Slide-Down"
        case .twoFixIndexDoubleTap: "Two-Fix Index-Double-Tap"
        case .twoFixMiddleDoubleTap: "Two-Fix Middle-Double-Tap"
        case .twoFixRingDoubleTap: "Two-Fix Ring-Double-Tap"
        case .twoFixOneSlideUp: "Two-Fix One-Slide-Up"
        case .twoFixOneSlideDown: "Two-Fix One-Slide-Down"
        case .twoFixOneSlideLeft: "Two-Fix One-Slide-Left"
        case .twoFixOneSlideRight: "Two-Fix One-Slide-Right"
        case .threeFingerTap: "Three-Finger Tap"
        case .threeFingerClick: "Three-Finger Click"
        case .threeFingerPinchIn: "Three-Finger Pinch-In"
        case .threeFingerPinchOut: "Three-Finger Pinch-Out"
        case .threeSwipeUp: "Three-Swipe-Up"
        case .threeSwipeDown: "Three-Swipe-Down"
        case .threeSwipeLeft: "Three-Swipe-Left"
        case .threeSwipeRight: "Three-Swipe-Right"
        case .fourFingerTap: "Four-Finger Tap"
        case .fourFingerClick: "Four-Finger Click"
        case .fourSwipeUp: "Four-Swipe-Up"
        case .fourSwipeDown: "Four-Swipe-Down"
        case .fourSwipeLeft: "Four-Swipe-Left"
        case .fourSwipeRight: "Four-Swipe-Right"
        case .pinkyToIndex: "Pinky-To-Index"
        case .indexToPinky: "Index-To-Pinky"
        case .leftSideScroll: "Left-Side Scroll"
        case .rightSideScroll: "Right-Side Scroll"
        }
    }

    var summary: String? {
        switch self {
        case .oneFixLeftTap:
            String(localized: "한 손가락을 올려 둔 채 그 왼쪽을 다른 손가락으로 탭합니다.")
        case .oneFixRightTap:
            String(localized: "한 손가락을 올려 둔 채 그 오른쪽을 다른 손가락으로 탭합니다.")
        case .oneFixOneSlide:
            String(localized: "검지를 올려 둔 채 중지를 아래로 밀면 창 이동, 위로 밀면 크기 조절을 시작합니다.")
        case .oneFixTwoSlideUp:
            String(localized: "검지를 올려 둔 채 중지와 약지를 함께 위로 밉니다.")
        case .oneFixTwoSlideDown:
            String(localized: "검지를 올려 둔 채 중지와 약지를 함께 아래로 밉니다.")
        case .oneFixPressTwoSlideUp:
            String(localized: "검지로 트랙패드를 누른 채 중지와 약지를 위로 밉니다.")
        case .oneFixPressTwoSlideDown:
            String(localized: "검지로 트랙패드를 누른 채 중지와 약지를 아래로 밉니다.")
        case .twoFixIndexDoubleTap:
            String(localized: "중지와 약지를 올려 둔 채 검지로 두 번 탭합니다.")
        case .twoFixMiddleDoubleTap:
            String(localized: "검지와 약지를 올려 둔 채 중지로 두 번 탭합니다.")
        case .twoFixRingDoubleTap:
            String(localized: "검지와 중지를 올려 둔 채 약지로 두 번 탭합니다.")
        case .twoFixOneSlideUp:
            String(localized: "중지와 약지를 올려 둔 채 검지를 위로 밉니다. 멈췄다 이어서 밀면 반복합니다.")
        case .twoFixOneSlideDown:
            String(localized: "중지와 약지를 올려 둔 채 검지를 아래로 밉니다. 멈췄다 이어서 밀면 반복합니다.")
        case .twoFixOneSlideLeft:
            String(localized: "중지와 약지를 올려 둔 채 검지를 왼쪽으로 밉니다. 멈췄다 이어서 밀면 반복합니다.")
        case .twoFixOneSlideRight:
            String(localized: "중지와 약지를 올려 둔 채 검지를 오른쪽으로 밉니다. 멈췄다 이어서 밀면 반복합니다.")
        case .threeFingerTap:
            String(localized: "세 손가락으로 동시에 가볍게 탭합니다.")
        case .threeFingerClick:
            String(localized: "세 손가락을 올린 채 트랙패드를 눌러 클릭합니다.")
        case .threeFingerPinchIn:
            String(localized: "세 손가락을 오므립니다.")
        case .threeFingerPinchOut:
            String(localized: "세 손가락을 벌립니다.")
        case .threeSwipeUp:
            String(localized: "세 손가락으로 위로 쓸어 올립니다.")
        case .threeSwipeDown:
            String(localized: "세 손가락으로 아래로 쓸어내립니다.")
        case .threeSwipeLeft:
            String(localized: "세 손가락으로 왼쪽으로 쓸어 넘깁니다.")
        case .threeSwipeRight:
            String(localized: "세 손가락으로 오른쪽으로 쓸어 넘깁니다.")
        case .fourFingerTap:
            String(localized: "네 손가락으로 동시에 가볍게 탭합니다.")
        case .fourFingerClick:
            String(localized: "네 손가락을 올린 채 트랙패드를 눌러 클릭합니다.")
        case .fourSwipeUp:
            String(localized: "네 손가락으로 위로 쓸어 올립니다.")
        case .fourSwipeDown:
            String(localized: "네 손가락으로 아래로 쓸어내립니다.")
        case .fourSwipeLeft:
            String(localized: "네 손가락으로 왼쪽으로 쓸어 넘깁니다.")
        case .fourSwipeRight:
            String(localized: "네 손가락으로 오른쪽으로 쓸어 넘깁니다.")
        case .pinkyToIndex:
            String(localized: "소지, 약지, 중지, 검지 순서로 하나씩 올린 뒤 한꺼번에 뗍니다.")
        case .indexToPinky:
            String(localized: "검지, 중지, 약지, 소지 순서로 하나씩 올린 뒤 한꺼번에 뗍니다.")
        case .leftSideScroll:
            String(localized: "트랙패드 왼쪽 가장자리에서 두 손가락을 위아래로 밀어 자동 스크롤합니다.")
        case .rightSideScroll:
            String(localized: "트랙패드 오른쪽 가장자리에서 두 손가락을 위아래로 밀어 자동 스크롤합니다.")
        }
    }
}

extension TrackpadGestureFamily {
    var localizedTitle: String {
        switch self {
        case .oneFix:
            String(localized: "한 손가락 고정")
        case .twoFix:
            String(localized: "두 손가락 고정")
        case .threeFinger:
            String(localized: "세 손가락")
        case .fourFinger:
            String(localized: "네 손가락")
        case .sequentialTouch:
            String(localized: "차례로 닿기")
        case .sideScroll:
            String(localized: "가장자리 스크롤")
        }
    }
}
