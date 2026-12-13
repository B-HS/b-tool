# 스레드와 자기 프로세스 재진입 점검 (2026-12-13)

v0.1.0 의 세 갈래 리뷰는 "코드가 어느 스레드에서 도는가" 는 봤지만 "그 스레드에서 부른 시스템 API 가 자기 프로세스의 UI 로 되돌아오는가" 는 보지 않았다. 그래서 설정 창 충돌(`docs/bug/settings-window-crash-2026-12-13.md`)을 놓쳤다. 이 문서는 그 틈을 메운 점검의 기준, 방법, 결과, 남은 위험을 적는다. 대상은 충돌 수정을 반영한 2026-12-13 작업 트리다. 코드를 바꾸면 2절의 방법으로 다시 확인한다.

## 1. 판정 기준

- 결함: 메인 스레드 밖에서 자기 프로세스의 AppKit·SwiftUI·접근성 코드를 실행하게 만드는 호출.
- 첫째 형태는 자기 프로세스로 가는 AX 요청이다. HIServices 는 이 요청을 IPC 로 보내지 않고 호출 스레드에서 AppKit 접근성 처리기를 바로 부른다(플랫폼 노트 i). v0.1.0 충돌이 이 형태다.
- 둘째 형태는 MainActor 격리 클로저를 시스템이 메인 밖에서 부르는 경우다. Swift 6 는 MainActor 로 추론된 클로저를 ObjC·preconcurrency API 에 넘기면 클로저 첫머리에 런타임 격리 검사를 넣는다. 일반 클로저는 `swift_task_isCurrentExecutor`, `@objc` 썽크는 `_checkExpectedExecutor` 를 쓴다. 메인 밖에서 불리면 `dispatch_assert_queue` 로 프로세스가 멈춘다. 충돌 보고서 3건의 맨 위 프레임과 같다.
- 시스템이 `@Sendable` 로 들여오는 완료 처리기는 nonisolated 라 이 검사가 없다. 대신 그 안에서 MainActor 상태에 닿으면 컴파일 진단이 난다. `NSWorkspace.openApplication(at:configuration:completionHandler:)` 가 그렇다. 스크래치 컴파일에서 MainActor 속성을 고치자 "can not be mutated from a Sendable closure" 가 나왔다.

## 2. 방법

1. `Sources` 전체에서 실행 경로를 만드는 코드를 grep 하고 각 경로를 읽었다. 대상은 `DispatchQueue`, `Thread`, `DispatchSource`, `Task`, `withCheckedContinuation`, refcon 을 쓰는 C 콜백, 완료 처리기, `NSEvent` 모니터, 알림, KVO, `Observations` 다.
2. AX 를 부르는 곳(`AXUIElement*`, `AXIsProcessTrusted*`)을 모두 나열하고 대상 프로세스를 확인했다(4절).
3. 앱 모듈 전체의 SIL 에서 런타임 격리 검사가 들어간 함수를 모두 뽑았다(215개). 그리고 각각을 누가 부르는지 분류했다(6절). 명령은 아래와 같다.
4. 콜백 클로저의 격리는 SDK 헤더와 스크래치 컴파일(`-swift-version 6 -typecheck`, `-emit-sil`)로 확인했다.
5. 전역 `NSEvent` 모니터가 처리기를 어느 스레드에서 부르는지는 `dyld_info -disassemble` 로 AppKit 을 읽어 확인했다(3절 표).

```sh
# Debug 빌드를 마친 derived data 를 쓴다
DD=<스크래치>/dd-audit
xcrun swiftc -module-name FourGesture -Onone -swift-version 6 -wmo -emit-sil \
  -sdk "$(xcrun --sdk macosx --show-sdk-path)" -target arm64-apple-macos26.0 \
  -I $DD/Build/Products/Debug -F $DD/Build/Products/Debug/PackageFrameworks -F $DD/Build/Products/Debug \
  -module-cache-path $DD/ModuleCache.noindex \
  @$DD/Build/Intermediates.noindex/FourGesture.build/Debug/FourGesture.build/Objects-normal/arm64/FourGesture.SwiftFileList \
  -o app.sil
awk '/^sil .*\{$/ { match($0, /@\$[^ ]+/); name = substr($0, RSTART + 1, RLENGTH - 1) }
     /function_ref @.*(swift_task_isCurrentExecutor|checkExpectedExecutor)/ { print name }' app.sil \
  | sort -u | xcrun swift-demangle --simplified
```

- lldb 로 실행 파일을 띄우지 않는다. 이 Mac 은 개발자 모드가 꺼져 있어, 디버거가 붙으려 하면 개발자 도구 접근 인증 요청이 생기고 SecurityAgent 가 뜬다. 2026-12-13 점검 중 한 번 그랬다. 그때 띄운 debugserver 두 개를 멈췄고, 화면에 SecurityAgent 창이 남지 않았으며 SecurityAgent 도 곧 끝났다. 시스템 라이브러리는 `dyld_info -arch arm64e -disassemble <경로>` 로 읽는다.

## 3. 메인 스레드 밖 경로

| 경로 | 스레드 | 부르는 API | 자기 프로세스 UI 로 돌아올 수 있는가 | 판정과 근거 |
| --- | --- | --- | --- | --- |
| MT 접촉 콜백(`MultitouchBridge.contactFrameCallback` → `receive`) | MultitouchSupport 의 기기별 스레드 | `ProcessInfo.systemUptime`, `Mutex`, `AsyncStream.Continuation.yield`, `TouchPipeline.process`. 인식기는 Foundation 만 쓰는 순수 값이다 | 아니오 | 문제 없음. 프레임 관찰자(`TrackpadStatusSection`, `IndexRingCalibrationSheet`)는 SwiftUI `.task`(MainActor)에서 순회한다. 콜백은 C 함수 포인터라 격리 검사가 없다. `MultitouchBridge` 는 상태를 `Mutex` 에만 둔 `Sendable` 이다 |
| 프레임 스트림 종료(`continuation.onTermination`) | 취소한 쪽(MainActor) 또는 스트림을 놓은 스레드 | `Mutex` | 아니오 | 문제 없음. nonisolated 클래스 안에서 만든 `@Sendable` 클로저다 |
| 이벤트 탭 콜백(`EventTap.handle`) | 전용 `Thread` `com.bhs.fourgesture.event-tap`(자기 run loop) | `CGEvent` 필드 읽기·쓰기, `CGEventSource.buttonState`, `CGEvent.tapEnable`, `TouchPipeline.buttonDown`·`buttonUp`·`assessScroll`, `ClickRouter`(`Mutex`), OSLog | 아니오 | 문제 없음. 자기 설정 창으로 가는 클릭도 이 콜백을 지나지만, 콜백은 결정만 돌려주고 AppKit 에 닿지 않는다. MainActor 를 기다리지 않는다 |
| 탭 스레드 시작(`Thread { runLoop(for:) }`) | 위와 같은 스레드 | `CFRunLoopAddSource`, `CFRunLoopRun` | 아니오 | 문제 없음 |
| 탭 권한 감시(`EventTap.removeIfPermissionRevoked`) | `com.bhs.fourgesture.event-tap-permission`(utility, `DispatchSourceTimer`) | `AXIsProcessTrusted()`, `CGEvent.tapEnable`, `CFMachPortInvalidate`, `CFRunLoopStop`, OSLog | 아니오 | 문제 없음. `AXIsProcessTrusted` 는 TCC 조회이고 요소 요청이 아니다 |
| 인식 기한 타이머(`TouchPipeline` 의 `DispatchSourceTimer`) | `com.bhs.fourgesture.recognizer-deadline`(userInteractive) | `TouchPipeline.advance` | 아니오 | 문제 없음 |
| 커서 조회 큐(`CursorApplicationLocator.accessibilityRole`) | `com.bhs.fourgesture.cursor-application`(userInitiated) | Finder 앱 요소의 `AXUIElementCopyElementAtPosition`, 찾은 요소의 `AXUIElementCopyAttributeValue(AXRole)` | 아니오(2026-12-13 수정 뒤) | 문제 없음. 큐에 넘기기 전에 MainActor 에서 창 소유자가 Finder 임을 확인한다. 소유자가 자기 프로세스면 그 앞에서 `nil` 로 끝난다. 앱 요소 히트 테스트는 그 앱의 창만 본다. 그래서 조회 사이에 자기 창이 그 자리를 덮어도 자기 프로세스로 가지 않는다(플랫폼 노트 i). v0.1.0 은 여기서 시스템 전체 요소로 물어 충돌했다 |
| 핫플러그(`MultitouchHotplugMonitor.matchingCallback`) | `com.bhs.fourgesture.multitouch-hotplug`(IOKit 알림 포트 큐) | `IOIteratorNext`, `IOObjectRelease`, `onChange` → `Task { @MainActor }` | 아니오 | 문제 없음. `onChange` 는 `@Sendable` 이고 MainActor 로는 `Task` 로만 넘긴다 |
| 스크립트 실행(`SystemCommandPerformer.runProcess`) | 전역 큐(userInitiated) | `Process.run`, `Pipe` 읽기, `waitUntilExit` | 아니오 | 문제 없음. 결과는 MainActor `Task`(`GestureActionPerformer.runScript`)가 `await` 로 받아 안내한다 |
| 앱 실행 완료 처리기(`SystemCommandPerformer.openApplication`, `AppDelegate.reopen`) | AppKit 의 concurrent 큐(헤더 주석) | OSLog, `Task { @MainActor in NSApplication.shared.terminate(nil) }` | 아니오 | 문제 없음. 처리기가 `@Sendable` 이라 격리 검사가 없다(1절, SIL 에 검사 없음). 자기 UI 에는 `Task { @MainActor }` 로만 닿는다 |
| 전역 스크롤 모니터(`FrameReceptionMonitor`) | AppKit 이 정한다. 아래 근거로 메인으로 본다 | 처리기 안에서 MainActor 상태(`trackpadScrollGestureCount`), `stop()`, `onFramesMissing` | 처리기가 곧 자기 상태 | 결함 확인 못 함(남은 위험 낮음). 처리기는 MainActor 로 추론되어 첫머리에 격리 검사가 있다(SIL). 메인 밖에서 불리면 이번 충돌과 같은 방식으로 멈춘다. AppKit 디스어셈블리(27.2)를 보면 `+[NSEvent addGlobalMonitorForEventsMatchingMask:handler:]` 는 `_GlobalObserverHandler` 를 창 서버 연결 알림 처리기로 등록한다. 그 처리기는 `NSEvent` 를 만든 뒤 큐를 바꾸지 않고 블록을 바로 부른다. 기본 창 서버 연결의 알림은 메인 run loop 에서 처리된다고 보지만 직접 관찰하지 않았다. 실험에는 다른 앱 위의 실제 스크롤 입력이 필요한데, 점검 시각에 사용자가 Mac 을 쓰지 않았고(유휴 약 14분) 합성 입력은 금지다. 노출도 좁다. 이 모니터는 프레임을 아직 한 번도 받지 못했고 트랙패드 말고 MT 기기가 없을 때만 켜지며, 첫 터치에서 꺼진다 |
| 지역 키 모니터(`ShortcutRecorderSheet`) | 메인(헤더: `-[NSApplication sendEvent:]` 가 이벤트를 보내기 전에 부른다) | `@State` 갱신, `NSEvent.removeMonitor` | 처리기가 곧 자기 UI | 문제 없음 |
| 수명·권한 알림(`SystemLifecycleObserver`, `AccessibilityPermissionMonitor`) | 알림은 어느 스레드에서든 올 수 있다. 순회는 MainActor `Task` 가 한다 | `NotificationCenter.notifications(named:)` | 처리 코드는 MainActor | 문제 없음 |
| SwiftUI 접근성과 뷰 갱신 | 메인. 다른 프로세스(VoiceOver 등)가 보낸 AX 요청도 메인 run loop 에서 처리된다 | 없음 | 없음 | 문제 없음. 자기 프로세스 안에서 메인 밖 스레드가 AX 를 부르는 곳이 없다(4절). 그래서 메인 밖에서 SwiftUI 접근성 코드가 도는 경로가 없다 |

## 4. AX 를 부르는 곳

| 위치 | 격리 | 대상 | 자기 프로세스로 갈 수 있는가 |
| --- | --- | --- | --- |
| `CursorApplicationLocator.accessibilityRole` | 커서 조회 큐 | Finder 앱 요소, 찾은 요소의 역할 | 없음. 창 소유자가 Finder 일 때만 부른다 |
| `AccessibilityWindowController.elementUnderCursor` | MainActor | 창 소유자의 앱 요소 | 없음. 소유자가 자기 pid 면 `nil` |
| `AccessibilityWindowController.frontmostFocusedWindow` | MainActor | 최전면 앱 | 없음. 최전면이 자기 pid 면 `nil` |
| `AccessibilityWindowController.activate` | MainActor | 찾은 창의 앱 | 없음. 창은 위 두 경로로만 얻는다 |
| `AccessibilityWindowController.closeAllWindows(ofApplication:)` | MainActor | `com.apple.finder` 의 모든 사본(Finder 의 Quit 만) | 없음 |
| `selectTabUnderCursor`, Move/Resize(`grabWindowUnderCursor`) | MainActor | `windowUnderCursor()` 의 결과 | 없음 |
| `AXIsProcessTrusted`, `AXIsProcessTrustedWithOptions` | MainActor, 탭 권한 감시 큐 | TCC | 요소 요청이 아니다 |

- 시스템 전체 요소(`AXUIElementCreateSystemWide`)는 쓰지 않는다.
- 직접 만든 요소와 히트 테스트로 얻은 요소에는 모두 메시지 시간 제한 1초를 건다. 시간 제한은 건 요소에만 적용된다(헤더: "sets it only for that object"). 이번 점검에서 커서 조회 큐의 "찾은 요소" 에 시간 제한이 빠진 것을 발견해 더했다. 빠져 있으면 Finder 가 히트 테스트에는 답하고 역할 읽기에서 멈출 때 전역 기본값(약 6초)까지 기다리고, 그동안 커서 조회가 모두 건너뛰어진다.

## 5. MainActor AX 가 자기 창이나 오버레이를 가리킬 때

- 오버레이 패널 세 개는 `ignoresMouseEvents = true` 라 `windowNumber(at:)` 가 건너뛴다. 커서 아래 앱·창은 그 아래 창이 된다. 창 액션이 오버레이로 가는 경로는 없다(`WindowOwnerTests`).
- 자기 설정 창, 시트, 상태 항목 메뉴는 창 소유자가 자기 pid 다. 커서 조회는 `nil`(직전 맥락 유지)이고 창 조회도 `nil` 이다. 그 결과는 다음과 같다.
  - 창 액션(Minimize, Zoom, Full Screen, Maximize 계열)은 아무 일도 하지 않고, Move/Resize 는 시작하자마자 취소된다.
  - 활성화가 붙은 키 액션(Close Tab, Hide, Refresh, Quit, Scroll to Top/Bottom, 사용자 단축키)은 활성화 실패로 생략된다.
  - 활성화가 없는 키 액션(Previous/Next Tab, New Tab, Copy 등)과 문자 제스처의 키는 최전면 앱이 받는다. 설정 창이 키 창이면 FourGesture 가 받는다. 예를 들어 문자 제스처에 Quit 을 묶었다면 FourGesture 가 끝난다. 다른 앱에 보낼 때와 같은 규칙이다.
  - 설정 창 위에서는 직전에 지나온 앱의 앱별 바인딩이 그대로 쓰인다. v0.1.0 부터 같은 규칙이다. 활성화가 필요한 동작은 위처럼 생략되므로 다른 앱에 Cmd+W·Cmd+Q 가 가지는 않는다.
- 판단: 지금 동작이 자연스럽다고 본다. 자기 창을 AX 로 조작하면 같은 프로세스 안에서 AppKit 접근성을 다시 들어간다. 또 자기 창에 Close Tab·Quit 이 가면 바인딩을 고치던 중 설정 창이나 앱이 닫힌다. 자기 창에도 창 액션이 되게 하려면 AX 가 아니라 AppKit(`NSWindow.performClose(_:)`, `miniaturize(_:)`)으로 따로 처리해야 한다. 이것은 정책 결정이라 제안만 하고 적용하지 않았다.
- 재진입: MainActor 의 AX 요청은 모두 다른 프로세스로 간다. 기다리는 동안 run loop 를 돌리지 않고 mach 메시지로 기다리므로, 그사이에 자기 UI 코드가 끼어들지 않는다. 상대 앱이 같은 순간 우리에게 AX 를 동기로 물으면 양쪽이 시간 제한(우리 쪽 1초)까지 기다린 뒤 풀린다.
- 다른 프로세스가 우리 창 위에 띄운 창(원격 파일 패널 `openAndSavePanelService` 등)은 그 서비스가 소유자라 서비스에 묻는다. v0.1.0 의 시스템 전체 요소와 같은 대상이다. 서비스가 이 요청을 처리하면서 우리 프로세스에 되묻는지는 확인하지 못했다. 되묻더라도 메인 스레드에서 1초 시간 제한으로 끝나고 죽지는 않는다.

## 6. 런타임 격리 검사가 들어간 함수(SIL, 215개)

| 분류 | 예 | 부르는 쪽 | 판정 |
| --- | --- | --- | --- |
| SwiftUI 뷰 클로저(`Binding` getter·setter, 버튼 동작, `@State` 초기값, `onSubmit`) | 충돌 프레임의 `LaunchAtLoginRow.body`, `GeneralSettingsView.body`, `ActionPicker.body` 클로저 | SwiftUI(메인) | 메인 밖에서 부르게 만들던 경로는 자기 프로세스 AX 뿐이었고, 그것을 없앴다 |
| `@objc` 썽크 | `AppDelegate` 수명 메서드, `SettingsWindowController.windowWillClose`, `TriStateCheckbox.Coordinator.click` | AppKit(메인) | 문제 없음 |
| 동기 고차 함수에 넘긴 클로저와 MainActor 함수 참조 썽크 | `compactMap`·`filter`·`first`·`withUnsafeBytes` 안의 클로저(`MultitouchDeviceController.start`, `CharacterKeyMap.current`, `SyntheticInputPoster.postKeys`, `ScreenCoordinates.visibleFrameOfCursorScreen` 등) | 같은 MainActor 호출 안에서 바로 | 문제 없음 |
| `withCheckedContinuation` 본문 | `CursorApplicationLocator.role(at:inApplication:)` | 부른 MainActor 에서 동기로 | 문제 없음. 큐로 넘기는 안쪽 클로저는 `@Sendable` 이라 검사가 없다 |
| `Observations` 클로저 | `AppModel.mirrorLaunchAtLoginState` | MainActor 격리로 실행 | 문제 없음 |
| `NSEvent` 모니터 처리기 | `FrameReceptionMonitor.start`, `ShortcutRecorderSheet.startRecording` | AppKit | 지역 모니터는 메인. 전역 모니터는 3절 |
| 프리뷰 | `#Preview` 생성 클로저 | Xcode 프리뷰 | 해당 없음 |

## 7. Observable 상태

- `@Observable` 타입(`GestureRuntime`, `AppModel`, `LaunchAtLoginController`, `AccessibilityPermissionMonitor`, 프리뷰 대역)은 모두 `@MainActor` 다. 메인 밖에서의 변경은 Swift 6(`SWIFT_STRICT_CONCURRENCY: complete`)이 컴파일 단계에서 막는다.
- `@unchecked Sendable`, `nonisolated(unsafe)`, `MainActor.assumeIsolated`, `DispatchQueue.main` 은 `Sources` 에 없다.
- refcon 으로 C 콜백에 넘기는 객체(`MultitouchBridge`, `MultitouchHotplugMonitor`, `EventTap`)는 상태를 `Mutex`·`Atomic` 에만 둔 `Sendable` 이다. KVO 와 Combine 은 쓰지 않는다.

## 8. 충돌 수정 검토

- 원인 제거: 코드에 시스템 전체 요소 히트 테스트가 없다. 메인 밖 AX 는 Finder pid 에만 간다. 자기 프로세스 판정은 AX 이전, MainActor 의 창 서버 조회에서 끝난다.
- 판정 정확도
  - 겹친 창: `windowNumber(at:)` 는 그 지점에서 마우스 다운을 받을 맨 위 창이다. 마우스를 통과시키는 창(오버레이, 화면 크기 Dock 창)은 건너뛴다.
  - 여러 화면: CG 전역 좌표(주 화면 왼쪽 위 원점)를 주 화면 높이(`NSScreen.screens[0]`)로 뒤집어 AppKit 전역 좌표로 바꾼다. 주 화면 위나 왼쪽 화면의 음수 좌표도 같은 식이다. 주 화면 맨 위 줄(CG y = 0)은 AppKit y = 주 화면 높이라 창 경계에 걸릴 수 있다. 그 자리는 메뉴 막대라 어느 쪽이든 결과는 `.unknown` 으로 같다.
  - 전체 화면 Space: 화면에 있는 창만 본다. 다른 Space 의 창은 고르지 않는다.
  - Dock: 소유자 Dock(`com.apple.dock`). 창 활성화는 실패해 활성화가 붙은 액션을 생략한다. v0.1.0 과 같다.
  - 메뉴 막대: Window Server 소유라 `.unknown`. 활성화가 붙은 키 액션도 생략한다. 의도한 동작 변경이다(`system-design.md` 12절).
  - 바탕화면: Finder 의 바탕화면 창이 잡히면 Finder(빈 영역이면 `AXScrollArea`)다. 잡히지 않으면 `.unknown` 이다.
  - 오버레이가 떠 있을 때: 건너뛰고 아래 창을 고른다.
- 권한이 없을 때: 창 서버 조회는 권한이 필요 없다. Finder AX 는 실패해 "빈 영역 아님" 이 된다. 권한 없이도 bundle id 를 알게 된 것은 의도한 변경이다.
- 성능: 터치 시작·끝에만 MainActor 에서 약 0.3 ms 걸린다(플랫폼 노트 i). 프레임마다 돌지 않는다.
- 결함: 찾은 요소의 시간 제한 누락(minor, 4절). 고쳤다.

## 9. 남은 위험

- 전역 `NSEvent` 모니터의 호출 스레드(3절). 메인이 아니면 프레임을 받지 못하는 Mac 에서 다른 앱을 스크롤할 때 이번과 같은 방식으로 죽는다. 확인 방법은 `docs/quality-assurance/system-test-debt.md` 에 있다.
- 창 서버 규칙(alpha 문턱, `ignoresMouseEvents` 건너뛰기, 메뉴 막대 소유자)은 27.2 실험 결과다. macOS 26 과 이후 버전에서는 `docs/utils/probe-cursor-window.swift` 로 다시 확인한다.
- 원격 파일 패널처럼 다른 프로세스가 우리 창 위에 띄운 창에 MainActor 가 AX 를 물을 때 1초까지 멈출 수 있다(5절).
