# 설정 창 위에서 트랙패드를 만지면 앱이 죽는 문제 (2026-12-13)

## 증상

- v0.1.0 (빌드 3) 충돌 보고서 3건: 2026-12-13 19:45:57, 19:46:02, 20:14:30. 메인이 `~/Library/Logs/DiagnosticReports` 에서 찾았다(사용자가 알린 것이 아니다).
- 모두 `EXC_BREAKPOINT (SIGTRAP)`. 충돌 스레드의 dispatch 큐는 `com.bhs.fourgesture.cursor-application` 이다.
- 충돌 스레드 프레임(위에서 아래로): `_dispatch_assert_queue_fail` ← `dispatch_assert_queue` ← `_swift_task_checkIsolatedSwift` ← `swift_task_isCurrentExecutorWithFlagsImpl` ← FourGesture 의 SwiftUI 클로저(`LaunchAtLoginRow.body`, `GeneralSettingsView.body`, `ActionPicker.body` 안의 `Binding` getter) ← SwiftUICore `Location.update` … `PlatformViewChild.updateValue` ← `ViewRendererHost.accessibilityNodes` ← `NSHostingView.accessibilityHitTest` ← `-[NSWindow accessibilityHitTest:]` ← `-[NSApplication accessibilityHitTest:]` ← AppKit `CopyElementAtPosition` ← HIServices `_AXXMIGCopyElementAtPosition` ← `_AXUIElementCopyElementAtPositionIncludeIgnored` ← `CursorApplicationLocator.lookUpCursorApplication()` ← `CursorApplicationLocator.locate()` 의 큐 블록.
- 같은 순간 메인 스레드는 SwiftUI 잠금을 기다리고 있었다(`sync_main_callback` → `_MovableLockLock` → `wait_for_lock`). 백그라운드 스레드가 SwiftUI 뷰 그래프 갱신을 쥐고 있었다는 뜻이다.
- 재현 조건: 손쉬운 사용 권한이 있고, 커서가 FourGesture 설정 창 위에 있을 때 트랙패드에 손가락을 대거나 뗀다.

## 원인

1. 터치가 시작되거나 끝나면(`TouchPipelineOutput.touchBegan`·`touchEnded`) 런타임이 `CursorApplicationLocator.locate()` 를 부른다.
2. v0.1.0 의 조회기는 전용 큐에서 `AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), 커서 위치)` 를 불렀다. 자기 프로세스인지 보는 pid 비교는 히트 테스트가 끝난 뒤에 있었다.
3. 커서 아래 창이 FourGesture 자신의 창이면 HIServices 는 이 요청을 IPC 로 보내지 않고 같은 프로세스 안에서 AppKit 의 접근성 처리기를 **호출 스레드에서** 바로 부른다(위 프레임의 `_AXXMIGCopyElementAtPosition` → `CopyElementAtPosition`). 그래서 메인 스레드 전용인 AppKit·SwiftUI 접근성 코드가 전용 큐 스레드에서 돈다.
4. SwiftUI 는 접근성 노드를 만들려고 뷰 그래프를 갱신하고, 그 과정에서 `Binding` getter 처럼 MainActor 에 격리된 클로저를 평가한다. Swift 6 런타임의 동적 격리 검사가 메인 스레드가 아님을 보고 프로세스를 멈춘다.
5. 설정 창의 일반 탭은 터치마다 손가락 수를 갱신하므로, 터치가 시작·끝나는 바로 그 순간 뷰 그래프에 처리하지 않은 변경이 있다. 이것이 조회와 겹쳐 거의 매번 죽었던 것으로 본다.

자동 테스트가 못 잡은 이유: 테스트 호스트는 런타임을 시작하지 않고 손쉬운 사용 권한도 없다. 런타임 테스트는 조회기 대역(`RuntimeRecordingEffects`)을 쓴다. 짧은 실행 확인 때는 터치가 없었다.

### 실험으로 확인한 것 (스크래치 독립 실행 파일, 손쉬운 사용 권한이 있는 터미널에서 실행)

같은 내용을 `docs/utils/probe-cursor-window.swift` 로 다시 확인할 수 있다(실행 방법은 `docs/memory/platform-notes.md` i절).

- 자기 창 위 지점을 백그라운드 큐에서 시스템 전체 요소로 히트 테스트하면, 자기 창의 `accessibilityHitTest(_:)` 재정의가 메인 스레드가 아닌 스레드에서 불렸다(`isMainThread=false`). 메인 스레드에서 같은 조회를 하면 메인 스레드에서 불렸다. 원인 3 이 사실이다.
- SwiftUI 창(`Binding` getter 가 있는 `Toggle`)을 띄우고 백그라운드 히트 테스트를 수백 번 반복해도, 메인 스레드에서 상태를 계속 바꿔도 실험 파일은 죽지 않았다. 뷰 그래프에 처리하지 않은 변경이 있는 순간과 히트 테스트가 겹치는 조건을 실험에서 만들지 못했다. 그래서 SwiftUI 충돌 자체는 재현하지 못했고, 충돌 경로는 위 보고서 3건의 프레임으로 확정했다.
- 손쉬운 사용 권한이 없는 상태에서도 자기 프로세스 요청이 같은 방식으로 처리되는지는 확인하지 않았다. 확인하려면 권한 없는 실행 주체(테스트 호스트 등)에서 AX 를 불러야 하는데, 테스트 호스트는 사용자 앱과 bundle id 가 같아 사용자의 손쉬운 사용 항목을 건드릴 수 있어 하지 않았다. 수정은 권한 유무와 무관하게 자기 프로세스로 가는 요청을 없앤다.

## 해결

커서 아래 앱을 접근성 API 가 아니라 창 서버로 먼저 알아내고, 자기 프로세스로는 AX 요청을 보내지 않는다.

- `WindowOwner.ofWindowReceivingClicks(at:)`(`Sources/Core/Windows/WindowOwner.swift`, MainActor): `NSWindow.windowNumber(at:belowWindowWithWindowNumber: 0)` 로 "그 지점에서 마우스 다운을 받을 맨 위 창" 을 얻고, `CGWindowListCopyWindowInfo(.optionIncludingWindow, 창 번호)` 의 `kCGWindowOwnerPID` 로 소유 프로세스를 찾고, `NSRunningApplication` 으로 bundle id 를 붙인다.
- `CursorApplicationLocator`(MainActor): 위 소유자가 자기 프로세스면 `nil`(맥락 유지, 기존 의미). 창이 없거나 커서 위치를 읽지 못하면 `.unknown`. 그 밖에는 bundle id 를 바로 돌려주고, Finder 일 때만 전용 큐에서 Finder 의 앱 요소(`AXUIElementCreateApplication(Finder pid)`, 메시지 시간 제한 1초)로 히트 테스트해 `AXScrollArea` 여부를 본다. 찾은 요소에도 시간 제한 1초를 건다(리뷰에서 빠진 것을 발견해 더함. 시간 제한은 건 요소에만 적용된다). Finder AX 조회가 진행 중이면 새 요청은 `nil` 로 건너뛴다(기존 규칙).
- `AccessibilityWindowController.elementUnderCursor()`(MainActor, 창 액션과 키 액션의 활성화): 같은 소유자 조회 → 자기 프로세스면 `nil` → 다른 프로세스면 그 앱 요소로 히트 테스트. 메인 스레드에서 돌아 죽지는 않았지만, 자기 설정 창 위에서는 액션 처리 도중 같은 프로세스의 SwiftUI 접근성 갱신을 동기로 다시 불렀다. 이제 코드 어디에도 시스템 전체 요소 히트 테스트가 없다.

같은 결과인지 확인한 것(실험)

- `NSWindow.windowNumber(at:)` 는 `ignoresMouseEvents = true` 인 창을 건너뛴다. 오버레이와 같은 설정의 패널을 자기 창 위에 겹쳤을 때 자기 창을, 다른 앱 창 위에 겹쳤을 때 그 앱 창을 돌려주었다. 시스템 전체 요소 히트 테스트도 같은 지점에서 오버레이를 건너뛰었다.
- 화면 전체를 10 x 8 격자로 나눈 79개 지점(자기 창 1개 지점 제외, 메뉴 막대는 격자에 들지 않음)에서 "시스템 전체 요소 히트 테스트" 와 "창 서버 소유자 → 그 앱 요소 히트 테스트" 의 pid 와 역할이 모두 같았다.
- 메뉴 막대만 다르다. 27.2 에서는 앱 메뉴와 모든 상태 항목이 Window Server 소유의 창 하나(레이어 24)다. 시스템 전체 요소는 앱 메뉴 자리에서 최전면 앱의 `AXMenuBar`, 상태 항목 자리에서 그 항목 앱의 요소(pid 가 제각각)를 돌려주지만, 창 서버로는 둘을 가릴 수 없다. Window Server 의 앱 요소로 묻으면 `kAXErrorCannotComplete` 가 바로(12 ms 안) 나온다.
- 창 목록에는 마우스를 통과시키는 Dock 의 화면 크기 창(레이어 20)이 맨 앞쪽에 있어, 창 목록을 좌표로 훑는 방식은 커서 아래 앱을 모두 Dock 으로 잘못 고른다. 그래서 창 목록 훑기 대신 `windowNumber(at:)` 를 쓴다.
- 테스트 호스트(화면 기록 권한 없음, 다른 프로세스 창 15개 중 이름이 보이는 창 2개)에서도 다른 프로세스 창 15개 모두 `kCGWindowOwnerPID` 와 `kCGWindowLayer` 가 있었다. 테스트 실행 동안 `tccd` 로그에 서비스 요청 기록은 없었다.
- 조회 비용: 창 번호 + 창 정보 + `NSRunningApplication` 1회에 약 0.3 ms(MainActor). 터치 시작·끝에만 부른다.

바뀐 의미

- 손쉬운 사용 권한이 없어도 커서 아래 앱의 bundle id 는 알 수 있다(예전에는 AX 실패로 `.unknown`, 즉 전역 바인딩). 권한이 필요 없는 동작(앱·파일·URL 열기, Dock 알림)의 앱별 바인딩이 권한 없이도 커서 아래 앱 기준으로 적용된다. Finder 빈 영역 판정은 여전히 권한이 필요하다.
- Finder 가 아닌 앱에는 커서 앱 조회에서 AX 를 부르지 않는다. 응답 없는 앱 위에서 조회가 막히던 경우가 Finder 로 줄었다.
- 창 액션의 커서 아래 히트 테스트가 시스템 전체 요소(기본 시간 제한 약 6초)에서 앱 요소(1초)로 바뀌어, 응답 없는 앱 위에서 MainActor 가 막히는 시간이 줄었다.
- 메뉴 막대 위: 커서 앱은 `.unknown`(전역 바인딩, v0.1.0 은 앱 메뉴 자리면 최전면 앱, 상태 항목 자리면 그 항목 앱)이고, 활성화가 붙은 키 액션(Close Tab, Quit 등)은 실행하지 않는다(v0.1.0 은 앱 메뉴 자리에서 최전면 앱에 키를 보냈다). 메뉴 막대를 최전면 앱으로 보면 다른 앱의 상태 항목 위에서도 Quit·Close Tab 이 최전면 앱에 가서, 3단계 리뷰의 "상태 항목 위에서는 최전면 앱에 키를 보내지 않는다" 를 깨뜨린다. 시스템 전체 요소로 묻는 방법은 FourGesture 자신의 상태 항목 위에서 다시 자기 프로세스로 들어간다. 그래서 보내지 않는 쪽을 골랐다(활성화 실패 시 생략하는 기존 원칙, `system-design.md` 12절).

## 회귀 테스트

- `CursorApplicationLocatorTests`(조회 경계를 대역으로 주입): 자기 프로세스 창이면 AX 조회 없이 `nil`, 다른 앱은 AX 조회 없이 bundle id, Finder 는 Finder pid 와 커서 위치로만 조회해 `AXScrollArea` 판정, 다른 역할이면 빈 영역 아님, 창이 없거나 커서 위치가 없으면 `.unknown`, Finder 조회 중 새 요청은 건너뜀.
- `WindowOwnerTests`(테스트 호스트에서 실제 창): 마우스를 받는 자기 창은 자기 프로세스로, 그 위에 실제 오버레이 패널(`GestureFeedbackOverlay.makePanel`)을 겹쳐도 아래 자기 창으로, 자기 창을 내리면 오버레이가 아니라 그 아래 다른 창으로 판정한다. 창 서버는 alpha 가 약 0.05 미만인 창을 클릭 대상으로 보지 않으므로 시험 창은 alpha 0.1, 24pt 로 1초 미만 보인다.
- 실제 충돌 경로(권한 있는 앱 + 설정 창 + 터치)는 테스트 호스트에서 재현할 수 없다(권한 없음, 런타임 미시작). 실기 확인 항목을 `docs/quality-assurance/first-run-checklist.md` 3절과 `system-manual-checks.md` "설정 창 위 터치" 절에 더했다.

## 재발 방지

- 규칙: FourGesture 자신의 프로세스로 가는 AX 요청을 만들지 않는다. 시스템 전체 요소(`AXUIElementCreateSystemWide()`)로 히트 테스트하지 않고, 창 서버로 소유자를 먼저 정한 뒤 다른 프로세스의 앱 요소에만 묻는다. 자기 프로세스로 가는 AX 요청은 호출 스레드에서 AppKit·SwiftUI 를 직접 실행하므로, 메인 스레드 밖이면 죽고 메인 스레드여도 액션 처리 중에 자기 UI 를 다시 들어간다.
- 메인 스레드 밖에서 도는 코드(멀티터치 콜백, 이벤트 탭 스레드, 파이프라인 타이머 큐, 커서 조회 큐, 탭 권한 감시 큐, 핫플러그 큐, 스크립트 실행 큐)는 AppKit·SwiftUI·자기 UI 상태에 닿지 않는다. 결과는 순서 채널이나 `Task { @MainActor }` 로만 넘긴다(`docs/memory/system-design.md` 2절).
- 점검 결과(2026-12-13): 위 경로를 모두 읽었고 이 결함 말고 같은 종류는 없었다. 목록은 `docs/memory/system-design.md` 2절 표 아래에 있다.
- 리뷰 점검(2026-12-13): 경로별 호출 API, SIL 에서 뽑은 런타임 격리 검사 215곳, AX 대상, 자기 창에 대한 액션을 다시 확인했다. 같은 종류의 결함은 확인되지 않았다. 전역 `NSEvent` 모니터 처리기만 메인 스레드라는 실험 근거가 없다(디스어셈블리 근거만 있음). 방법과 표는 `docs/memory/threading-audit.md` 에 있고, 코드를 바꾼 뒤에는 그 2절 명령으로 다시 점검한다.
