# 시스템 계층 설계 (시스템 1·2)

작성일 2026-12-12. 2단계 시스템 1 작업(멀티터치 브리지, 파이프라인, 런타임, 설정 저장, 권한, 로그인 항목, 수명)과 시스템 2 작업(이벤트 탭, 액션 실행, 창 조작, 자동 스크롤, 그리기 커서)의 결과다. 3단계 통합에서 실제 인식기 연결, 커서 아래 앱 조회 경계, 터치 끝 조회, 엄지와 세 손가락 충돌 안내를 반영했다(`docs/memory/integration-notes.md`). 3단계 리뷰 수정(`docs/bug/review-2026-12-12.md`)에서 활성화 실패·화면 잠금 시 액션 생략, 이벤트 탭 설치 조건과 MainActor 밖 권한 감시, 탭 재활성화 때 버튼 상태 맞추기, 레코드 개수 상한, 3손가락 드래그 겹침을 반영했다. 2026-12-13 설정 창 충돌 수정(`docs/bug/settings-window-crash-2026-12-13.md`)에서 커서 아래 앱·창 조회를 창 서버 소유자 먼저로 바꿨다(3.1, 10절). 계약은 `docs/memory/architecture.md`(이하 아키텍처)를 따르고, 이 문서는 `Sources/Tools/Gestures/Core` 안의 내부 구조를 적는다. 시스템 2 의 내용은 8~12절이다.

## 1. 구성 요소

| 파일 | 타입 | 역할 |
| --- | --- | --- |
| `Multitouch/MultitouchFramework.swift` | `MultitouchFramework`, `MultitouchFrameworkUnavailable` | `dlopen`/`dlsym` 브리지. 필수 심볼 8개(`MTDeviceCreateList`, `MTRegisterContactFrameCallbackWithRefcon`, `MTUnregisterContactFrameCallback`, `MTDeviceStart`, `MTDeviceStop`, `MTDeviceIsBuiltIn`, `MTDeviceGetDeviceID`, `MTDeviceGetSensorSurfaceDimensions`)를 한 번에 검사하고, 하나라도 없으면 빠진 이름 목록으로 실패를 돌려준다. 라이브러리 자체가 없으면 필수 심볼 전체를 빠진 것으로 보고한다. `MTDeviceGetService` 는 선택 심볼이다 |
| `Multitouch/MultitouchRecord.swift` | `MultitouchRecord` | 96바이트 원시 레코드 → `TouchContact`, 레코드 배열 → `TouchFrame`. 오프셋은 플랫폼 노트 a4. 상태 값은 거르지 않고 모두 담는다. 개수는 프레임워크 버퍼 크기인 32개(`maximumCount`)로 자른다 |
| `Multitouch/MultitouchBridge.swift` | `MultitouchBridge` | MT 콜백의 refcon 대상. 기기 포인터 → `TrackpadDevice` 표, `touchFrames()` 관찰자 목록, 콜백에서 프레임을 만들어 관찰자와 파이프라인에 넘긴다 |
| `Multitouch/MultitouchDeviceController.swift` | `MultitouchDeviceController`, `MultitouchDeviceInventory` | MainActor. 기기 열거, 트랙패드 분류, 콜백 등록, 시작, 중지 |
| `Multitouch/MultitouchHotplugMonitor.swift` | `MultitouchHotplugMonitor` | IOKit `AppleMultitouchDevice` 연결·해제 알림을 전용 직렬 큐에서 받는다 |
| `Multitouch/TouchPipeline.swift` | `TouchPipeline` | `Mutex` 안의 인식기, timestamp clamp, 설정 스냅샷, 앱 맥락, 순서 채널, `nextDeadline` 타이머, 스냅샷 기반 클릭 해석 |
| `Multitouch/TouchPipelineOutput.swift` | `TouchPipelineOutput`, `ClickDecision` | 순서 채널 원소(터치 시작·끝, 제스처 이벤트, 클릭 액션)와 이벤트 탭에 돌려주는 클릭 결정 |
| `Multitouch/ApplicationContext.swift` | `ApplicationContext`, `CursorApplication` | 커서 아래 앱, 최전면 앱, Finder 빈 영역 여부. 맥락 규칙으로 뺄 제스처(`excludedGestures`)와 `GestureRecognizerConfiguration(settings:applicationContext:)` |
| `Multitouch/FrameReceptionMonitor.swift` | `FrameReceptionMonitor` | `framesNotReceived` 판정용 전역 스크롤 관찰 |
| `System/GestureRuntime.swift` | `GestureRuntime` | `GestureRuntimeControlling` 구현. 조립, 소비 루프, 수명, 권한 감시와 이벤트 탭 자리, 맥락 갱신 |
| `System/SystemEffects.swift` | 내부 경계 프로토콜 6개, `SystemEffects`, `SystemEffects.live(pipeline:presenter:)` | 런타임과 부작용 구현 사이의 경계(4절)와 실제 구현 조립 |
| `Events/EventTap.swift` | `EventTap` | 이벤트 탭 생성·제거, 전용 스레드와 run loop, 탭 콜백, 재활성화와 버튼 상태 맞추기, 클릭 재작성, 스크롤 억제, 설치 중 권한 감시(8절) |
| `Events/ClickRouter.swift` | `ClickRouter`, `ClickRoute`, `ClickRewrite` | 버튼별 down·dragged·up 짝 맞추기 상태 머신(순수 값) |
| `Events/SyntheticInputPosting.swift` | `SyntheticInputPosting`, `KeyCombination`, `MediaKey` | 합성 입력 경계 |
| `Events/SyntheticInputPoster.swift` | `SyntheticInputPoster` | 키·미디어 키·클릭·버튼 업·스크롤·커서 이동 post, 합성 이벤트 표시와 판별 |
| `Events/CharacterKeyMap.swift` | `CharacterKeyMap` | 현재 자판 배열에서 문자 → 키 코드 |
| `Events/AutoScroller.swift` | `AutoScroller`, `AutoScrollAccumulator` | 자동 스크롤 픽셀 변환과 post(11절) |
| `Events/DrawingCursorController.swift` | `DrawingCursorController` | 한 손가락 그리기의 커서 저장·숨김·복귀(11절) |
| `Actions/ActionPlanner.swift` | `ActionPlanner`, `ActionStep` | `GestureAction` → 실행 단계 목록(순수 함수, 9절) |
| `Actions/GestureActionPerformer.swift` | `GestureActionPerformer` | 단계 실행, 권한 확인, 실패 안내 |
| `Actions/SystemCommandPerforming.swift` | `SystemCommandPerforming`, `SystemCommand` | Dock 알림·앱·파일·URL·스크립트 경계 |
| `Actions/SystemCommandPerformer.swift` | `SystemCommandPerformer` | `CoreDockSendNotification`(dlsym)과 대체 실행, `NSWorkspace`, `osascript` |
| `Actions/ActionFailure.swift` | `ActionFailure` | 사용자에게 보일 실패 문구(`Core.xcstrings`) |
| `Windows/WindowControlling.swift` | `WindowControlling`, `ManipulatedWindowAccessing`, `WindowTarget`, `WindowPlacement` | 창 조작 경계 |
| `Windows/AccessibilityWindowController.swift` | `AccessibilityWindowController` | AX 창 조회·활성화·전체 화면·최소화·확대·배치·Finder 창 닫기·Safari 탭 선택, Move/Resize 대상 창(10절) |
| `Windows/WindowGeometry.swift` | `ScreenCoordinates`, `WindowPlacementGeometry`, `WindowPlacementMemory`, `WindowManipulationGeometry` | 좌표 변환, Maximize 계열 프레임과 원래 크기 기억, Move/Resize 계산(순수 값) |
| `Windows/WindowManipulator.swift` | `WindowManipulator` | Move/Resize 세션, 커서 추적, 표시기 호출, 실패 시 취소 |
| `Windows/WindowOwner.swift` | `WindowOwner` | 한 지점에서 클릭을 받을 맨 위 창의 소유 프로세스와 bundle id(창 서버, AX 없음, MainActor. 3.1절) |
| `System/SystemLifecycleObserver.swift` | `SystemLifecycleObserver`, `SystemLifecycleEvent` | `NSWorkspace`·`NSApplication` 알림 → 잠자기, 깨우기, 세션, 앱 활성화, 최전면 앱 변경 |
| `System/CursorApplicationLocator.swift` | `CursorApplicationLocator` | 커서 아래 앱(`WindowOwner`)과 Finder 빈 영역 여부(Finder 앱 요소 AX)를 조회(`CursorApplicationLocating` 구현, MainActor) |
| `System/SystemTrackpadPreferences.swift` | `SystemTrackpadPreferences` | 시스템 트랙패드 설정 읽기, 충돌 계산, 트랙패드 설정 화면 열기 |
| `System/AccessibilityPermissionMonitor.swift` | `AccessibilityPermissionMonitor` | UI 표시용 손쉬운 사용 권한 상태 |
| `System/LaunchAtLoginController.swift` | `LaunchAtLoginController`, `LaunchAtLoginState(status:)` | `SMAppService.mainApp` 로그인 항목 |
| `Settings/JSONSettingsStore.swift` | `JSONSettingsStore` | 설정 파일 읽기·백업·합쳐서 저장 |
| `Settings/Logger+Core.swift` | `CoreLogSeverity`, `CoreLogFilter`, `Logger.coreMultitouch` 등 | 로그 범주와 사용자 로그 수준 적용 |

문자열은 `String(localized:table: "Core")` 와 `Sources/Resources/Core.xcstrings`(한국어 원문, 영어, 일본어)를 쓴다. 로그인 항목 오류 문구와 `ActionFailure` 의 실패 문구 7개다.

## 2. 스레드와 잠금

| 실행 위치 | 하는 일 |
| --- | --- |
| MT 기기별 스레드 | `MultitouchBridge.contactFrameCallback` → 기기 표 조회(`Mutex`) → `TouchFrame` 복사 → 관찰자에게 yield(`Mutex`) → `TouchPipeline.process`(파이프라인 `Mutex`) |
| 이벤트 탭 스레드(`com.bhs.fourgesture.event-tap`, userInteractive) | 탭 설치마다 하나 만든다. 자기 run loop 에 탭 소스를 붙이고 `CFRunLoopRun`. 콜백에서 `TouchPipeline.buttonDown`/`buttonUp`/`assessScroll` 을 동기 호출하고 `ClickRouter`(`Mutex`)로 짝을 맞춘다. MainActor 호출과 AX 조회는 하지 않는다(8절) |
| 스크립트 실행(전역 큐, userInitiated) | `osascript` 프로세스를 띄우고 끝날 때까지 기다린다. 결과는 MainActor `Task` 로 받아 실패를 안내한다 |
| 파이프라인 타이머 큐(`com.bhs.fourgesture.recognizer-deadline`, userInteractive) | `DispatchSourceTimer` 가 울리면 `advance(to: systemUptime)` |
| 커서 조회 큐(`com.bhs.fourgesture.cursor-application`, userInitiated) | 커서 아래 창이 Finder 일 때만 Finder 앱 요소로 AX 히트 테스트와 역할 읽기. 자기 프로세스에는 요청하지 않는다. 한 번에 하나만 돌고, 진행 중이면 새 요청을 건너뛴다(MainActor 의 `isLocating`) |
| 핫플러그 큐(`com.bhs.fourgesture.multitouch-hotplug`) | IOKit 알림을 받아 `Task { @MainActor }` 로 재생성 예약만 넘긴다 |
| 탭 권한 감시 큐(`com.bhs.fourgesture.event-tap-permission`, utility) | 탭이 설치된 동안만 1초마다 `AXIsProcessTrusted()`. `false` 면 그 자리에서 `removeEventTap()`(8절) |
| MainActor | 순서 채널 소비 루프, 기기 시작·중지, 권한 감시, 수명 알림, 설정 저장, 맥락 갱신과 `configure` 요청, 커서 아래 창의 소유자 조회(창 서버), 액션 실행(키·마우스 post, AX 창 조작, Dock 알림, `NSWorkspace`), Move/Resize 커서 추적(16ms 간격 `Task`), 탭 설치·제거 |

메인 스레드 밖 경로 점검(2026-12-13, `docs/bug/settings-window-crash-2026-12-13.md`). 자기 프로세스로 가는 AX 요청은 호출 스레드에서 AppKit·SwiftUI 접근성 코드를 그대로 실행한다. 그래서 어느 스레드에서도 자기 프로세스에 AX 를 묻지 않고(시스템 전체 요소 히트 테스트 없음), 메인 스레드 밖 코드는 AppKit·SwiftUI·자기 UI 상태에 닿지 않는다. 같은 날 리뷰에서 경로별 호출 API, SIL 의 런타임 격리 검사 215곳, AX 대상, 자기 창에 대한 액션을 다시 점검했다(`docs/memory/threading-audit.md`). 아래 표는 그 요약이다.

| 경로 | 닿는 것 | 판정 |
| --- | --- | --- |
| MT 콜백(`MultitouchBridge`) | 기기 표·관찰자 `Mutex`, `AsyncStream` yield, 파이프라인 | UI 쪽 관찰자(`TrackpadStatusSection`, `IndexRingCalibrationSheet`)는 SwiftUI `.task`(MainActor)에서 순회한다 |
| 이벤트 탭 스레드(`EventTap.handle`) | 파이프라인, `ClickRouter`, `CGEventSource.buttonState`, OSLog | AX·AppKit 없음 |
| 탭 권한 감시 큐 | `AXIsProcessTrusted()`, 탭 제거 | TCC 조회만 한다. 요소 조회 아님 |
| 파이프라인 타이머 큐 | `advance` | 파이프라인만 |
| 커서 조회 큐 | Finder 앱 요소 AX | 자기 프로세스 제외는 큐에 넘기기 전에 MainActor 에서 끝낸다 |
| 핫플러그 큐 | `Task { @MainActor }` 로 재생성 예약 | UI 없음 |
| 스크립트 실행 큐 | `Process`, 파이프 | 결과는 MainActor 에서 안내. `NSWorkspace.openApplication` 완료 처리기(임의 스레드)는 로그만 남긴다 |
| `NSEvent` 전역·지역 모니터(`FrameReceptionMonitor`, `ShortcutRecorderSheet`) | MainActor 상태 갱신 | 지역 모니터는 메인 스레드의 이벤트 처리 중에 불린다. 전역 모니터도 메인 스레드라고 본다. AppKit 은 처리기를 창 서버 연결 알림 처리기(`_GlobalObserverHandler`)에서 큐 전환 없이 부른다(디스어셈블리). 실제 스크롤 입력이 필요해 실험하지는 않았다. 처리기는 MainActor 클로저로 컴파일되어 첫머리에 격리 검사가 있으므로(SIL), 메인 밖에서 불리면 같은 방식으로 멈춘다(`threading-audit.md` 3절) |
| 알림(`SystemLifecycleObserver`, `AccessibilityPermissionMonitor`) | `notifications(named:)` | MainActor `Task` 에서 순회한다 |

- 파이프라인 `Mutex<TouchPipelineState>` 가 보호하는 것: 인식기(`any GestureRecognizer`), 마지막으로 넘긴 timestamp, 설정 스냅샷, `ApplicationContext`, 기기별 접촉 수, 예약한 deadline, 순서 채널 continuation. 아키텍처 3절과 같다.
- 모든 호출은 잠금 안에서 `max(t, 직전 t)` 로 clamp 한 뒤 인식기를 부른다. `advance(to:)` 도 clamp 한 값을 넘긴다(인식기는 직전 이하이면 no-op).
- 인식기 결과는 잠금을 쥔 채 순서 채널(`AsyncStream`, 무제한 버퍼) 하나에 yield 한다. 빈 결과는 yield 하지 않는다.
- 매 호출 뒤 잠금 안에서 `nextDeadline` 을 읽어 바뀌었을 때만 타이머를 다시 건다. 지연은 `deadline - systemUptime` 을 `DispatchTime.now()` 에 더해 계산한다(두 시계의 기준이 달라도 상대 시간만 쓴다). 타이머 경로의 `advance` 는 판정이 남아 있으면 항상 다시 건다(일찍 울린 경우 대비).
- 시계: 프레임 timestamp 는 MT 콜백 진입 시각의 `ProcessInfo.processInfo.systemUptime` 이다. MT 가 주는 timestamp 와 `systemUptime` 의 관계는 실기 프레임이 없어 확인하지 못했으므로(6절) 아키텍처 2.1 의 "다르면 콜백 진입 시각" 쪽을 기본으로 골랐다. 같은 시계로 확인되면 `MultitouchBridge.contactFrameCallback` 에서 넘기는 값만 바꾸면 된다.
- `@unchecked Sendable`, `nonisolated(unsafe)`, `DispatchQueue.main.sync`, 콜백 스레드의 `MainActor.assumeIsolated` 는 쓰지 않았다.

### refcon 수명

- `MTUnregisterContactFrameCallback` 은 잠금 없이 슬롯만 비우고 `MTDeviceStop` 이 콜백 종료를 기다리는지 모른다(플랫폼 노트 a7, 미검증 15). 그래서 refcon 대상(`MultitouchBridge`)은 `MultitouchDeviceController` 를 만들 때 `Unmanaged.passRetained` 로 한 번 retain 하고 해제하지 않는다. 브리지가 쥔 파이프라인도 함께 프로세스 끝까지 남는다. 런타임은 앱마다 하나라 추가 비용이 없다.
- `MultitouchHotplugMonitor` 도 알림 포트를 만들 때 자신을 한 번 retain 한다. 알림 포트는 한 번 만들고 없애지 않는다. 런타임이 멈춰 있으면 알림을 무시한다.

## 3. 흐름

### 3.1 프레임과 맥락

1. MT 콜백 → `TouchFrame`(거르지 않음, 좌표 변환 없음) → 관찰자(`touchFrames()`) → `TouchPipeline.process`.
2. 파이프라인은 기기별 접촉 수(`isInContact`)를 기록하고, 모든 기기의 합이 0 에서 1 이상이 되는 프레임에서 `.touchBegan` 을 인식기 결과보다 먼저, 1 이상에서 0 이 되는 프레임에서 `.touchEnded` 를 인식기 결과 뒤에 yield 한다. 기기 재생성(`reset`) 때 접촉 수 기록을 지운다.
3. MainActor 가 `.touchBegan` 이나 `.touchEnded` 를 받으면 인식이 켜져 있을 때 `SystemEffects.cursorApplication.locate()`(실제는 `CursorApplicationLocator`)를 비동기로 부르고, 결과가 바뀌었으면 `updateApplicationContext` → 파이프라인이 구성을 새로 만들어 이전 구성과 다를 때만 `configure` 한다. 조회는 비동기라 터치의 첫 프레임은 직전 조회 결과로 판정된다. 터치 끝 조회는 3단계 통합에서 더했다. 포인팅으로 커서를 다른 앱 위로 옮긴 뒤 이어지는 터치가 첫 프레임부터 그 앱의 구성을 쓰게 하려는 것이다(Side Scroll 은 손가락 수가 2 로 오르는 첫 프레임에서 진입을 판정한다).
4. 최전면 앱은 `NSWorkspace.didActivateApplicationNotification` 마다 같은 경로로 갱신한다.
5. 맥락 규칙(`ApplicationContext.excludedGestures`): 커서 아래 앱이 Safari(`com.apple.Safari`)·Firefox(`org.mozilla.firefox`)면 Three-Swipe-Left/Right, 커서가 Finder 의 `AXScrollArea` 위면 One-Fix One-Slide 를 `availableGestures` 에서 뺀다.

커서 조회(`CursorApplicationLocator.locate()`, MainActor)

1. 진행 중인 Finder 조회가 있으면 `nil`(이번 결과 없음).
2. `CGEvent(source: nil).location` 에서 `WindowOwner.ofWindowReceivingClicks(at:)`: `NSWindow.windowNumber(at:belowWindowWithWindowNumber: 0)`(그 지점에서 마우스 다운을 받을 맨 위 창. `ignoresMouseEvents` 창과 alpha 가 약 0.05 미만인 창은 건너뛴다) → `CGWindowListCopyWindowInfo(.optionIncludingWindow)` 의 `kCGWindowOwnerPID` → `NSRunningApplication.bundleIdentifier`. 화면 기록 권한 없이 읽히는 키만 쓴다(창 이름 `kCGWindowName` 은 쓰지 않는다). 커서 위치나 창이 없으면 `.unknown`.
3. 소유자가 FourGesture 자신이면 `nil`(맥락 유지). 설정 창, 열린 메뉴, 시트가 여기에 든다. 오버레이 패널 세 개는 마우스를 통과시키므로 2 에서 이미 건너뛰고 그 아래 앱을 고른다(`WindowOwnerTests`).
4. Finder 가 아니면 `CursorApplication(bundleIdentifier:, isOverFinderScrollArea: false)` 를 바로 돌려준다. AX 를 부르지 않는다. 메뉴 막대는 앱 메뉴와 다른 앱의 상태 항목이 모두 Window Server 소유 창 하나라(27.2) bundle id 가 없어 `.unknown` 이다. FourGesture 자신의 상태 항목도 같을 것으로 보지만 앱을 띄우지 않아 직접 보지는 않았다. 따로 된 자기 창이라면 3 에 따라 `nil` 이다. v0.1.0 은 앱 메뉴 자리면 최전면 앱, 상태 항목 자리면 그 항목 앱이었다(12절 결정).
5. Finder 면 커서 조회 큐에서 Finder 앱 요소(`AXUIElementCreateApplication`, 메시지 시간 제한 1초)로 `AXUIElementCopyElementAtPosition` → 찾은 요소에도 시간 제한 1초를 걸고 역할을 읽어 `AXScrollArea` 면 빈 영역. 시간 제한은 건 요소에만 적용된다(헤더). 권한이 없거나 실패하면 빈 영역 아님.

자기 프로세스로는 AX 요청을 보내지 않는다. 시스템 전체 요소로 히트 테스트하면 커서가 자기 창 위일 때 HIServices 가 요청을 같은 프로세스 안에서 호출 스레드로 처리해, 메인 스레드 전용 SwiftUI 코드가 큐 스레드에서 돌고 Swift 6 격리 검사로 앱이 죽었다(v0.1.0, `docs/bug/settings-window-crash-2026-12-13.md`). 권한이 없어도 bundle id 는 알 수 있으므로 권한이 필요 없는 동작의 앱별 바인딩은 권한 없이도 적용된다(v0.1.0 은 `.unknown`). Finder 가 멈춰 AX 가 시간 제한까지 막혀도(히트 테스트와 역할 읽기가 각각 1초) MainActor 는 기다리지 않는다. 전역 `AXUIElementSetMessagingTimeout` 은 바꾸지 않는다.

### 3.2 순서 채널 소비 (MainActor)

`TouchPipelineOutput`

| 원소 | 처리 |
| --- | --- |
| `.touchBegan` | 프레임 수신 확인(`framesNotReceived` 해제), 커서 앱 갱신 |
| `.touchEnded` | 커서 앱 갱신 |
| `.gestureEvents([GestureEvent])` | 아래 표 |
| `.clickAction(TrackpadGesture, GestureAction)` | 탭 스레드가 스냅샷으로 해석한 클릭 액션. `lastRecognizedGesture` 갱신, 세션이 활성일 때 `GestureActionPerforming.perform` |

| 이벤트 | 처리 |
| --- | --- |
| `.discrete(id)` | `lastRecognizedGesture` 갱신. 세션 활성, 인식 켜짐일 때 현재 설정과 맥락으로 `resolvedAction` → `nil`·`.none`·`isAllowed` 위반이면 무시 → `perform` |
| `.windowManipulation` | 짝 방어: 진행 중이 아니면 `.modeChanged`·`.ended` 무시, 진행 중이면 `.began` 무시. `.began` 에서 `beginWindowManipulation(mode, cancel:)`. `cancel` 은 `pipeline.cancelWindowManipulation(at: systemUptime)` 을 부르고, 엔진의 `.ended` 가 채널로 돌아와 `endWindowManipulation` 이 불린다 |
| `.autoScroll` | 같은 짝 방어. `beginAutoScroll`, `autoScroll(verticalPixels:)`, `endAutoScroll` |
| `.characterDrawing` | 같은 짝 방어. 모든 이벤트를 `presenter.present` 로 넘긴다. 한 손가락 방식은 `.began` 에서 `saveCursorForDrawing` → `present(.began)` → `hideCursorForDrawing`, 종료(`.ended`/`.cancelled`)에서 `restoreCursorAfterDrawing` → `present`. 이어 오는 `.discrete(.character)` 는 최전면 앱 기준으로 실행된다 |

세션이 비활성이면(빠른 사용자 전환) 액션을 실행하지 않는다. 화면이 잠겨 있으면 `GestureActionPerformer` 가 실행 직전에 걸러 낸다(9절). 연속 제스처의 종료 처리는 세션과 무관하게 한다.

### 3.3 클릭 (이벤트 탭 → 파이프라인)

`TouchPipeline.buttonDown(_:) -> ClickDecision` 이 아키텍처 2.4 의 규칙을 잠금 안에서 끝낸다.

1. clamp → `recognizer.buttonDown` → `assessment.events` 를 `disposition` 과 무관하게 채널에 yield(아키텍처 2.4 규칙 1. 클릭 시각으로 정산된 미뤄 둔 Four-Finger Tap 이 `.pass` 와 함께 올 수 있다).
2. `disposition == .suppress` → `.suppress`.
3. `clickGesture` 가 없거나 인식이 꺼져 있으면 `.pass`.
4. 스냅샷 설정과 마지막 맥락의 커서 앱으로 `resolvedAction`. `nil`·`.none`·`isAllowed` 위반이면 `.pass`.
5. `BuiltInAction.clickConversion` 이 있으면 `.convert(conversion)`.
6. 그 밖에는 `.clickAction(gesture, action)` 을 채널에 yield 하고 `.suppress`.

이벤트 탭은 결과에 따라 down 을 통과·버림·제자리 변환하고, 짝이 되는 dragged·up 에 같은 처리를 한다(8절).

### 3.4 수명

| 시점 | 처리 |
| --- | --- |
| `start(with:)` | 이미 실행 중이면 `apply` 만 한다. 아니면 `isRunning`, 설정 적용, 소비 루프(첫 시작 때 한 번 만들고 끝내지 않는다), 수명 알림, 시스템 트랙패드 설정 읽기와 충돌 계산, 최전면 앱, 핫플러그, 기기 시작, 권한 감시 |
| `apply(_:)` | 설정 스냅샷과 구성 갱신. 인식이 켜짐에서 꺼짐(`isEnabled` 또는 `isTrackpadEnabled`)으로 바뀌면 `reset` 도 한다. 충돌 다시 계산. 인식 켜짐 여부가 바뀌면 이벤트 탭 조건을 다시 판정(3.5) |
| `stop()` | 권한 감시·재생성 예약·수명 알림 중지, 이벤트 탭 제거, 기기 중지와 `reset`, 상태 초기화. 소비 루프는 살려 두어 `reset` 이 낸 종료 이벤트를 처리한다 |
| 잠자기(`willSleep`) | 기기 중지와 `reset`, 이벤트 탭 제거(트랙패드 0개) |
| 깨우기(`didWake`, `screensDidWake`), 세션 활성 | 1초 뒤 기기 목록 재생성 |
| 세션 비활성 | 액션 중지, 기기 중지와 `reset`, 이벤트 탭 제거 |
| 앱 활성화 | 권한·이벤트 탭 확인, 시스템 트랙패드 설정 다시 읽기 |
| 핫플러그 | 마지막 알림 1초 뒤 기기 목록 재생성(모두 해제 → `reset` → 새 목록 → 등록·시작 → 이벤트 탭 조건 판정) |

기기는 런타임이 실행 중이고 세션이 활성인 동안 인식 켜짐 여부와 무관하게 켜 둔다. 그래서 `touchFrames()` 가 인식을 끈 보정 중에도 프레임을 받는다. MT 는 접촉이 있을 때만 콜백하므로 대기 비용은 없다.

`GestureRuntimeStatus` 는 값이 바뀔 때만 대입해 SwiftUI 갱신을 줄인다. `isRunning` 은 `start`~`stop` 사이를 뜻하고, 기기 상태는 `availability` 와 `devices` 로 본다.

### 3.5 권한과 이벤트 탭 자리

`start(with:)` 이후 1초 간격(앱 활성화 때도)으로 탭 조건을 판정한다. 조건은 `AXIsProcessTrusted()` 가 참이고, 인식이 켜져 있고(`settings.isRecognitionActive`), 트랙패드가 1개 이상(`status.devices`)인 것이다. 조건이 맞고 탭이 없으면 `EventTapControlling.installEventTap()`, 조건이 깨졌고 탭이 있으면 즉시 `removeEventTap()`. 인식을 끈 동안이나 트랙패드·MultitouchSupport 가 없는 Mac 에서는 탭이 모든 클릭·스크롤을 가로챌 이유가 없고, 플랫폼 노트 b3 의 입력 정지 위험만 남기 때문이다. 1초 주기 말고도 인식 켜짐 여부가 바뀐 `apply`, 기기 시작 뒤, 잠자기·세션 비활성으로 기기를 멈춘 뒤에 바로 판정한다. 결과는 `isEventTapActive` 로 `status.isEventTapActive` 에 반영한다. 조건이 맞는데 설치가 실패하면 다음 주기에 다시 시도한다. 탭 구현은 8절이다.

이 판정은 MainActor 에서 돈다. 같은 MainActor 의 AX 호출이 응답 없는 앱 때문에 몇 초 막히면 권한 철회 뒤 제거가 늦어지므로, 설치된 탭은 `EventTap` 자신이 utility 큐 타이머로도 권한을 감시해 바로 제거한다(8절).

`AccessibilityPermissionMonitor` 는 UI 표시용이다. 생성 때는 아무것도 조회하지 않는다(조회만으로 손쉬운 사용 목록에 항목이 생기므로, 플랫폼 노트 b1). UI 가 `refresh()` 를 부르면 그때부터 앱 활성화 때와 1초 간격으로 계속 읽는다. 허용된 뒤에도 읽는 것은 실행 중 권한 철회를 메뉴 상태에 반영하기 위해서다(액세서리 앱은 메뉴 막대 메뉴를 열어도 활성화되지 않을 수 있다). `requestAccess()` 만 시스템 대화상자를 띄운다.

### 3.6 설정 저장과 로그 수준

- 파일: `~/Library/Application Support/FourGesture/settings.json`(`URL.applicationSupportDirectory`). 테스트는 `init(fileURL:)` 로 임시 경로를 쓴다.
- `load()`: 대기 중인 저장을 먼저 쓴 뒤 읽는다. 파일이 없으면 기본값. 읽기 오류나 디코드 오류(JSON 문법 오류, 최상위가 객체가 아님)면 원본을 `settings.json.unreadable-yyyyMMdd-HHmmss-SSS` 로 옮기고 기본값을 돌려준다. 옮기지 못하면 그 실행 동안 쓰기를 막아 읽지 못한 파일을 덮어쓰지 않는다.
- `save(_:)`: 마지막 값만 남기고 250ms 뒤 한 번 쓴다. `flush()` 는 즉시 쓴다. JSON 은 `prettyPrinted`, `sortedKeys`, 원자적 쓰기.
- 로그 수준: `load()`·`save()` 가 `preferences.logLevel` 을 `CoreLogFilter` 에 적용한다. quiet 는 오류만, standard 는 notice 이상, info 는 info 이상, debug 는 전부 기록한다. 기록은 OSLog(서브시스템 `com.bhs.fourgesture`, 범주 `multitouch`·`runtime`·`settings`·`event-tap`·`actions`·`windows`)이고 메시지에 기기 ID·경로·창 제목 같은 식별 정보를 넣지 않는다. debug 로그는 지금 하나다: 커서 아래 앱이 바뀌면 `runtime` 범주에 bundle id 와 맥락 규칙으로 뺀 제스처(`excludedGestures`)를 남긴다. 실기에서 Safari·Finder 빈 영역의 맥락 규칙을 확인하는 데 쓴다.

### 3.7 시스템 제스처 충돌

- 읽기: `com.apple.AppleMultitouchTrackpad` 와 `com.apple.driver.AppleBluetoothMultitouch.trackpad` 의 키(플랫폼 노트 e2)를 `CFPreferencesCopyAppValue` 로 읽는다. 어느 쪽이든 0 이 아니면 켜짐. 두 도메인 모두 키가 없으면 macOS 기본값을 가정한다: 탭하여 클릭·3손가락 탭 찾아보기·3손가락 드래그는 꺼짐, 나머지는 켜짐(`[추정]`, 시스템 설정 UI 와 대조하지 않음).
- 계산: 인식이 켜져 있고, 시스템 제스처가 켜져 있고, 겹치는 FourGesture 제스처에 효과 있는 바인딩(켜짐, `.none` 아님, `isAllowed`)이 전역이나 어느 앱 항목에든 있을 때 충돌로 보고한다.

| 시스템 제스처 | 겹치는 FourGesture 제스처 |
| --- | --- |
| 3손가락 탭으로 찾아보기 | Three-Finger Tap |
| 3손가락 드래그 | One-Fix Two-Slide-Up/Down, One-Fix-Press Two-Slide-Up/Down, Two-Fix One-Slide 4방향, Three-Finger Click, Three-Finger Pinch-In/Out, Three-Swipe 4방향 |
| 3손가락 좌우 스와이프 | Three-Swipe-Left/Right |
| 3손가락 상하 스와이프 | Three-Swipe-Up/Down |
| 4손가락 좌우 스와이프 | Four-Swipe-Left/Right |
| 4손가락 상하 스와이프 | Four-Swipe-Up/Down |
| 엄지와 세 손가락으로 오므리기(앱, `fourFingerPinch`) | Three-Swipe-Down, Four-Swipe-Down |
| 엄지와 세 손가락으로 펼치기(데스크탑 보기, `fiveFingerPinch`) | Three-Swipe-Up, Four-Swipe-Up |
| 오른쪽 가장자리 2손가락(알림 센터) | Right-Side Scroll |
| 탭하여 클릭, 2손가락 보조 클릭, 2손가락 더블 탭 | 없음 |

엄지와 세 손가락 오므리기·펼치기는 3단계에서 더했다(`engine-review.md` 10절 3번). case 이름은 설정 키를 따르지만 시스템 설정의 제스처는 엄지와 세 손가락이다. 엄지가 아래 엄지로 걸러지면(나머지보다 0.4 이상 아래) 세 손가락 스와이프로, 걸러지지 않으면 엄지까지 네 손가락의 세로 이동으로 보아 네 손가락 스와이프로 인식된다(합성 입력 16가지씩, `SystemGestureFalsePositiveTests.testThumbAndThreeFingerPinchEmitsOnlyVerticalSwipes`). 핀치·탭 계열은 나오지 않았다. 실기 비율은 미검증이다.

탭하여 클릭은 One-Fix 탭의 클릭 억제(엔진 `buttonDown`)가 다루고, 2손가락 탭은 거의 동시에 닿아야 해서 고정 손가락이 먼저 있는 One-Fix 탭과 구분된다고 보고 경고하지 않는다. 사용자가 끄기 어려운 기본 설정이라 경고가 잡음이 되기 때문이다. 실기에서 겹침이 보이면 표에 더한다.

- 3손가락 드래그는 3단계 리뷰에서 넓혔다. 시스템 드래그의 마우스 다운은 탭에 물리 클릭처럼 오고 엔진이 구별하지 못하므로(`engine-review.md` 10절 6번), 세 손가락 다운은 Three-Finger Click 이 되고 눌림 상태가 One-Fix Two-Slide 를 Press 변형으로 바꾼다. Two-Fix One-Slide 와 Three-Finger Pinch 는 세 손가락이 움직이는 동안 시스템 드래그가 함께 시작될 수 있어서 넣었다(실기 미확인).
- 앱에는 기본 바인딩이 없어 새 설치에는 충돌이 없다(2026-12-13). v0.1.0 의 기본 바인딩(테스트용 표 `jitouchDefaults`)에서는 Three-Finger Tap(가운데 클릭)과 3손가락 찾아보기, 그리고 3손가락 드래그를 켠 경우 One-Fix Two-Slide-Down(Close Tab)·One-Fix-Press Two-Slide-Down(Quit)이 충돌한다(`SystemGestureConflictTests` 로 고정).
- `openTrackpadSettings()` 는 `x-apple.systempreferences:com.apple.Trackpad-Settings.extension` 을 연다(URL 동작 미검증).

### 3.8 `framesNotReceived` 판정

기기는 동작 중인데 트랙패드 프레임이 한 번도 오지 않은 동안만 판정한다.

- 조건: 이 프로세스에서 아직 접촉 프레임(`.touchBegan`)을 본 적이 없고, 트랙패드가 1개 이상이며, 트랙패드가 아닌 MT 기기(Magic Mouse 등)가 없다. 트랙패드가 아닌 MT 기기가 있으면 연속 스크롤이 어디서 왔는지 가릴 수 없어 판정하지 않는다.
- 증거: `NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel)` 로 `phase == .began` 인 스크롤(트랙패드형 스크롤 제스처 시작)을 센다. 3번이 되면 `availability = .framesNotReceived`.
- 해제: 첫 `.touchBegan` 에서 감시를 끄고 `.available` 로 되돌린다. 이후에는 다시 판정하지 않는다.
- 한계: 부드러운 스크롤을 phase 와 함께 합성하는 서드파티 마우스 드라이버가 있으면 오판할 수 있다. 전역 스크롤 관찰에 권한이 필요 없다는 것은 미검증이다(6절).

## 4. 내부 경계 프로토콜

모두 `@MainActor`, `Sources/Tools/Gestures/Core/System/SystemEffects.swift`. 런타임은 `SystemEffects` 묶음으로 받는다. `CursorApplicationLocating` 은 3단계 통합에서 더했다. 런타임이 AX 조회기를 직접 만들면 `.touchBegan` 경로를 테스트에서 실제 AX 없이 재현할 수 없어서다.

| 프로토콜 | 요구 사항 | 실제 구현 |
| --- | --- | --- |
| `EventTapControlling` | `isEventTapActive`, `installEventTap()`, `removeEventTap()` | `EventTap`(8절) |
| `GestureActionPerforming` | `perform(_:for:in:options:)` | `GestureActionPerformer`(9절). `options` 는 런타임이 가진 설정의 `actionOptions` 다 |
| `WindowManipulationPerforming` | `beginWindowManipulation(_:cancel:)`, `changeWindowManipulationMode(to:)`, `endWindowManipulation()` | `WindowManipulator`(10절) |
| `AutoScrollPerforming` | `beginAutoScroll(from:)`, `autoScroll(verticalPixels:)`, `endAutoScroll()` | `AutoScroller`(11절) |
| `DrawingCursorControlling` | `saveCursorForDrawing()`, `hideCursorForDrawing()`, `restoreCursorAfterDrawing()` | `DrawingCursorController`(11절) |
| `CursorApplicationLocating` | `locate() async -> CursorApplication?`(`nil` = 이번 결과 없음, 맥락 유지) | `CursorApplicationLocator`(3.1절) |

연결: `GestureRuntime(presenter:makeRecognizer:)` 는 `SystemEffects.live(pipeline:presenter:)` 로 실제 구현을 조립한다. 조립만으로는 탭 생성, 이벤트 post, AX 호출, 심볼 조회를 하지 않는다(`dlsym` 은 첫 Dock 알림 때 한 번). 테스트는 내부 생성자 `init(presenter:makeRecognizer:makeEffects:)` 로 기록용 대역을 꽂는다(`Tests/Gestures/Core/Support/RuntimeRecordingEffects.swift`. 커서 앱 조회 결과, 조회 횟수, 창 조작 취소 클로저도 이 대역이 가진다). 전체 경로 테스트는 같은 생성자에 실제 `GestureActionPerformer` 와 `RecordingActionEffects` 를 넣는다(`Tests/Gestures/Integration`).

부작용 구현은 다시 세 경계 뒤에 둔다. 테스트는 기록용 대역(`Tests/Gestures/Core/Support/RecordingActionEffects.swift`)으로 무엇을 보내려 했는지만 본다.

| 경계 | 실제 구현 | 하는 일 |
| --- | --- | --- |
| `SyntheticInputPosting` | `SyntheticInputPoster` | 키 조합, 미디어 키, 클릭, 왼쪽 버튼 업, 픽셀 스크롤, 커서 이동 post |
| `WindowControlling`, `ManipulatedWindowAccessing` | `AccessibilityWindowController` | AX 창 조회·활성화·조작 |
| `SystemCommandPerforming` | `SystemCommandPerformer` | Dock 알림, 앱·파일·URL 열기, 스크립트 실행 |

권한 확인은 `isAccessibilityTrusted: @MainActor () -> Bool`(실제는 `AXIsProcessTrusted`)를, 화면 잠금 확인은 `isScreenLocked: @MainActor () -> Bool`(실제는 `CGSessionCopyCurrentDictionary()` 의 `CGSSessionScreenIsLocked`, 키가 없으면 거짓)을 생성자로 받는다. 런타임이 이미 1초마다 같은 권한 함수를 부르므로 조회가 새 부작용을 만들지 않는다.

## 5. UI 가 알아야 할 것

- `GestureRuntime` 은 생성만으로 아무것도 시작하지 않는다. `AppModel` 이 `start(with:)` 를 부른다. 앱 종료 때는 `stop()` 과 `JSONSettingsStore.flush()` 를 부른다.
- 앱 조립은 `GestureRuntime(presenter: overlay) { TrackpadGestureRecognizer(configuration: $0) }` 다(3단계 통합. 2단계의 대역 인식기는 지웠다).
- `AccessibilityPermissionMonitor.state` 는 `refresh()` 를 부르기 전까지 `.notGranted` 다. `AppModel` 이 시작할 때 `refresh()` 를 부른다.
- `LaunchAtLoginController` 는 생성 때 실제 상태를 읽는다. `AppPreferences.launchAtLogin` 미러는 `AppModel` 이 `state.isOn` 으로 맞춘다(시스템 상태가 단일 출처).
- `systemGestureConflicts` 는 `start(with:)`·`apply(_:)`·앱 활성화 때 갱신된다. `start` 전에는 빈 배열이다.
- `GestureFeedbackPresenting` 호출 규칙(시스템 2)
  - `presentActionFailure(_:)`: 현지화된 한 줄 문구. 권한이 없을 때는 제스처마다 같은 문구가 반복될 수 있으므로 UI 가 같은 문구를 합치거나 잠시 무시해야 한다.
  - `showWindowManipulation(_:at:)`: Move/Resize 시작과 모드 전환 때마다 불린다. 이미 보이면 아이콘만 바꾼다.
  - `moveWindowManipulationIndicator(to:)`: 커서가 움직일 때 최대 약 60 Hz.
  - `hideWindowManipulation()`: 세션마다 정확히 한 번(정상 종료, 취소 모두). 시작에 실패한 세션은 show 도 hide 도 부르지 않는다.
  - 위치는 AppKit 전역 좌표다(주 화면 높이로 뒤집어 변환).
- Select Tab Above Cursor 는 Safari 에서만 동작한다(사양 7.1 처럼 Safari 앱 항목에서만 보이는 편이 맞다).
- 런타임을 `start(with:)` 하면 손쉬운 사용 권한이 있고 인식이 켜져 있고 트랙패드가 있을 때 활성 이벤트 탭이 설치된다. XCTest 호스트로 앱이 뜰 때는 `start` 를 부르지 않는 편이 안전하다(테스트 호스트는 ad-hoc 서명이라 지금은 권한이 없다).

## 6. 실기 확인 결과

| 시점 | 방법 | 결과 |
| --- | --- | --- |
| 시작 | `docs/utils/probe-multitouch.swift` 에 콜백 진입 `systemUptime` 차이, 좌표 범위, 상태 전이를 더한 스크래치 사본, 20초 | 기기 1개 등록·시작·중지 성공, 프레임 0개 |
| 끝 | 원본 프로브 20초, 확장 사본 20초, 시스템 1 코드(`MultitouchFramework`, `MultitouchDeviceController`, `MultitouchBridge`, `TouchPipeline`)를 그대로 묶은 스크래치 실행 파일 20초를 동시에 | 원본·확장 프로브 모두 등록·시작·중지 성공, 프레임 0개. 시스템 1 코드는 `DeviceUsagePairs` 로 내장 기기 1개를 트랙패드로 분류(트랙패드 아닌 MT 기기 0개), 표면 156 x 96 mm, 등록·시작·중지 성공, 프레임 0개 |

- 이 Mac 의 내장 기기는 `AppleMultitouchDevice` 서비스 자체에 `DeviceUsagePairs`(`(1,2)`, `(1,1)`, `(13,5)`, `(0xFF00,12)`)가 있다(읽기 전용 IORegistry 조회로 확인). 분류는 서비스와 부모를 함께 찾는다.
- 3단계 통합(같은 날): 원본 프로브 20초, 기기 1개 등록·시작·중지 성공, 프레임 0개. 통합된 Debug 앱 7초 실행에서 `multitouch devices=1 trackpads=1 running=1` 로그를 확인했다(`integration-notes.md` 5절).
- 사용자가 트랙패드를 만지지 않아 프레임을 받지 못했다. 그래서 다음은 여전히 미검증이고, 변환은 플랫폼 노트 레이아웃과 Jitouch 사양의 좌표 의미(0~1, y 는 위쪽)를 그대로 따른다.
  - 좌표 방향과 범위: 변환식 없이 원시 정규화 값을 그대로 쓴다. 실기에서 y 가 사용자 쪽으로 커지면 `MultitouchRecord.contact(at:)` 에서 `1 - y` 로 바꾼다.
  - 상태 번호: 0~7 을 헤더 이름 순서로 대응했다.
  - 속도 단위: 원시 값을 그대로 `TouchVelocity` 에 넣었다. 계약은 정규화 단위/초이고 원시 단위는 모른다.
  - 콜백 timestamp 와 `systemUptime`: 비교하지 못해 콜백 진입 시각의 `systemUptime` 을 쓴다(2절).
  - 권한 없이 프레임이 오는지: 확인하지 못했다. `framesNotReceived` 판정(3.8)이 이 경우를 알린다.
- 다시 확인하는 방법: 스크래치에 둔 확장 프로브와 같은 방식(콜백 진입 `systemUptime - timestamp`, 좌표 최소·최대, 상태 전이 기록)을 쓰거나, `docs/utils/probe-multitouch.swift` 로 20초 동안 트랙패드에 손가락 1~3개를 올리고 위아래로 움직인다.

## 7. 결정과 근거

- 프레임 시계는 콜백 진입 `systemUptime`: 실기 확인 전에는 같은 시계를 보장하는 쪽이 안전하다. 탭 스레드·타이머와 같은 시계라 clamp 가 크게 개입하지 않는다.
- 커서 앱 조회의 소유자 판정은 MainActor 에서, Finder 빈 영역 AX 조회만 전용 큐에서 한다. 창 서버 조회(약 0.3 ms)는 다른 앱의 응답과 무관하고 `NSWindow.windowNumber(at:)` 가 MainActor API 다. AX 는 멈춘 앱 위에서 시간 제한까지 막힐 수 있어 큐에 둔다. 큐로 넘기기 전에 자기 프로세스를 걸러, 큐에서는 다른 프로세스에만 묻는다(2026-12-13 충돌 수정). 결과 적용과 `configure` 요청은 MainActor 에서 한다.
- 창 목록을 좌표로 훑지 않고 `windowNumber(at:)` 를 쓴다: 창 목록 맨 앞쪽에 마우스를 통과시키는 Dock 의 화면 크기 창(레이어 20)이 있어 훑기는 모든 지점을 Dock 으로 고른다. 창 목록에는 마우스 통과 여부가 없다(플랫폼 노트 i).
- 스냅샷 기반 클릭 해석은 해석과 채널 yield 가 파이프라인 잠금 안에서 일어나야 하므로(아키텍처 2.4, 3절) `TouchPipeline.buttonDown` 에 두었다. 이벤트 탭은 `ClickDecision` 만 적용한다. 아키텍처 6절 표도 3단계에서 이에 맞게 고쳤다.
- 커서 아래 앱은 터치 시작과 끝에 조회한다(3.1절). 조회를 MT 스레드에서 동기로 하면 첫 프레임부터 맞는 맥락을 쓸 수 있지만, AX 는 다른 프로세스와의 IPC 라 MT 콜백을 막을 수 있어 쓰지 않는다.
- 기기는 인식이 꺼져 있어도 켜 둔다: `touchFrames()` 계약을 단순하게 지키고, MT 가 접촉 중에만 콜백해 비용이 없다.
- 충돌 경고에서 탭하여 클릭과 보조 클릭을 뺐다(3.7).
- `AccessibilityPermissionMonitor` 는 생성 때 조회하지 않는다. 시스템 계층이 스스로 TCC 를 건드리는 경로를 만들지 않기 위해서다.

## 8. 이벤트 탭 (시스템 2)

- 위치와 종류: `.cgSessionEventTap`, `.headInsertEventTap`, `.defaultTap`(활성). 관심 이벤트는 left·right 의 down·dragged·up 과 `scrollWheel` 이다. `tapDisabledByTimeout`·`tapDisabledByUserInput` 은 마스크와 무관하게 온다.
- 설치(`installEventTap`, MainActor): `Mutex<EventTapResources?>` 안에서 `CGEvent.tapCreate` → 곧바로 `tapEnable(false)` → run loop 소스 생성 → 저장. 그다음 설치 번호를 넘겨 전용 `Thread` 를 띄운다. 스레드는 잠금 안에서 설치 번호가 같을 때만 자기 run loop 에 소스를 붙이고 `tapEnable(true)` 한 뒤 `CFRunLoopRun`. 소스가 붙기 전에는 탭이 꺼져 있어 입력이 지연되지 않는다.
- 제거(`removeEventTap`): 잠금 안에서 `tapEnable(false)` → `CFMachPortInvalidate` → 저장한 run loop 에 `CFRunLoopStop` → 비운다. 스레드가 아직 소스를 붙이기 전이면 설치 번호가 맞지 않아 그냥 끝난다. 권한을 잃으면 런타임이 다음 감시 주기(1초 이내)에 이것을 부르고, MainActor 가 막혀 있어도 아래 권한 감시가 1초 안에 부른다(플랫폼 노트 b3).
- 권한 감시: `EventTap` 은 전용 utility 큐의 `DispatchSourceTimer` 를 하나 가진다. 설치 때 1초 주기로 켜고 제거 때 멈춘다. 울릴 때 탭이 있고 `AXIsProcessTrusted()` 가 거짓이면 `removeEventTap()` 을 부른다. `EventTap` 은 `Sendable` 이고 자원은 `Mutex` 안에 있어 어느 스레드에서 불러도 된다.
- 버튼 상태 맞추기: 탭이 꺼져 있던 동안(`tapDisabledBy*`)이나 제거되어 있던 동안 지나간 up 은 엔진에 닿지 않는다. 그래서 다시 켤 때와 설치할 때, 라우터에 down 이 기록된 버튼마다 `CGEventSource.buttonState(.hidSystemState, button:)` 를 읽는다. 떼어진 버튼은 `pipeline.buttonUp` 을 보내고 기록을 지운다. 아직 눌린 버튼은 기록을 남겨 뒤이은 dragged·up 이 down 과 같은 방식으로 바뀌게 한다(가운데 클릭 변환이 짝을 잃지 않게). 제거할 때는 기록을 지우지 않는다(다음 설치에서 같은 규칙으로 맞춘다). 버튼 상태 읽기는 생성자 인자로 바꿀 수 있어 테스트가 고정 값을 넣는다.
- refcon 은 `EventTap` 자신(`passUnretained`)이다. 콜백은 탭 스레드의 run loop 에서만 불리고, 그 스레드의 클로저가 `self` 를 강하게 잡고 있으므로 run loop 가 끝날 때까지 살아 있다.
- CF 타입(`CFMachPort`, `CFRunLoop`, `CFRunLoopSource`)은 Sendable 이 아니다. 그래서 잠금 밖으로 꺼내지 않고 생성·사용·무효화를 모두 `withLock` 안에서 한다. refcon 포인터도 잠금 클로저 안에서 만든다(밖에서 만들면 region 분석이 포트를 호출자 격리 영역에 묶는다. `-typecheck` 로는 드러나지 않고 SIL 단계에서 오류가 난다).
- 콜백 처리 순서(`EventTap.handle`)
  1. 진입 시각 `systemUptime` 을 읽는다.
  2. `tapDisabledBy*` 이면 버튼 상태를 맞추고(떼어진 버튼만 엔진에 up, 기록 삭제) `tapEnable(true)` 로 다시 켠 뒤 통과.
  3. `eventSourceUserData == SyntheticInputPoster.eventUserData` 인 이벤트(자기 합성)는 파이프라인에 알리지 않고 통과.
  4. 스크롤: 가운데 클릭 변환 중이면 버린다(평가 안 함). 아니면 `ScrollSample`(세로·가로 = point delta, 0 이면 fixed-point delta, `isContinuous`)로 `assessScroll` → `.suppress` 면 버린다.
  5. 버튼: down 은 `buttonDown` → `ClickDecision` 을 `ClickRouter` 에 기록, up 은 `buttonUp` 을 알린 뒤 기록을 지운다. dragged 는 파이프라인에 보내지 않는다.
  6. 경로 적용: `.pass` 그대로, `.drop` 은 `nil`, `.rewrite` 는 같은 이벤트의 `type`, `mouseEventButtonNumber`(왼 0, 오 1, 가운데 2)를 바꾸고 Command 변환이면 `.maskCommand` 를 더한다(플랫폼 노트 d3).
- `ClickRouter` 는 버튼별 결정을 down 에서 up 까지 기억하는 순수 값이다. 기록 없는 dragged·up 은 통과다. 탭이 꺼졌다 켜지거나 설치될 때 이미 떼어진 버튼의 기록만 지운다(`forget`, 사라진 up 때문에 억제가 남지 않게).
- 잠금 순서: 파이프라인 `Mutex` 와 라우터 `Mutex` 는 중첩하지 않는다(파이프라인 호출이 끝난 뒤 라우터를 잡는다).

## 9. 액션 실행 (시스템 2)

`GestureActionPerformer.perform` = `ActionPlanner.steps` 로 단계 목록을 만들고 → 단계가 없으면 끝 → 화면이 잠겨 있으면(`CGSessionCopyCurrentDictionary()` 의 `CGSSessionScreenIsLocked`) info 로그만 남기고 아무것도 하지 않음 → 손쉬운 사용이 필요한 단계가 있는데 권한이 없으면 `presentActionFailure(권한 문구)` 후 아무것도 하지 않음 → 단계를 차례로 실행, 실패(`ActionFailure`)는 `presentActionFailure`. 활성화 단계가 실패하면 나머지 단계를 실행하지 않는다(아래).

대상 앱과 창: 트랙패드 제스처는 커서 아래 앱(`ApplicationContext.cursor`)과 커서 아래 창(`.underCursor`), 문자 제스처는 최전면 앱과 그 포커스 창(`.frontmost`)이다. 창 활성화(`activateWindowUnderCursor`: 창 `AXRaise` + 앱 `AXFrontmost = true`)는 트랙패드 제스처에만 붙고 항상 첫 단계다. 결과는 `Bool` 이다. 커서 아래 요소의 창을 찾아 `AXFrontmost` 설정이 성공하면 참, 창이 없거나 설정이 실패해도 그 요소의 프로세스가 이미 최전면 앱이면 참(키가 같은 앱에 간다), 그 밖에는 거짓이다. 거짓이면 키·Full Screen 키 대체·Press 제스처의 버튼 업을 포함한 나머지 단계를 실행하지 않는다. Dock·메뉴 막대 상태 항목·바탕화면 위에서 Quit 이나 Close Tab 이 최전면 앱에 가지 않게 하려는 것이다. 2026-12-13 부터는 메뉴 막대 전체(앱 메뉴 자리 포함)에서 거짓이다(10절, 12절). 활성화 없이 키를 보내는 액션(Previous/Next Tab, Open Recently Closed Tab, New·Copy 등)은 그대로 최전면 앱이 받는다.

| 액션 | 단계 (트랙패드 제스처, 일반 앱) |
| --- | --- |
| Previous / Next Tab | Ctrl+Shift+Tab / Ctrl+Tab (활성화 없음) |
| New Tab, New, Open, Save, Copy, Paste | Cmd+T, N, O, S, C, V (활성화 없음) |
| Open Link in New Tab | 커서 위치 Cmd+왼쪽 클릭 |
| Close Tab, Hide, Refresh, Quit | 활성화 + Cmd+W, H, R, Q |
| Open Recently Closed Tab | Shift+Cmd+T (활성화 없음. 키를 받는 최전면 앱이 Safari 면 Cmd+Z) |
| Select Tab Above Cursor | Safari 에서만 AX 로 커서 x 에 걸린 탭 누르기 |
| Full Screen | 활성화 + AX `AXFullScreen` 반전 → 안 되면 `AXFullScreenButton` 누르기 → 그래도 안 되면 Ctrl+Cmd+F |
| Minimize / Zoom | 활성화 + `AXMinimized = true`(안 되면 최소화 버튼) / 줌 버튼 누르기 |
| Maximize, Left, Right / Un-Maximize | 활성화 + 커서 화면의 보이는 영역 전체·왼쪽 절반·오른쪽 절반 / 기억한 원래 프레임(10절) |
| Show Desktop, Mission Control, Application Windows, Launchpad, Application Switcher | `CoreDockSendNotification` 의 `com.apple.showdesktop.awake`, `com.apple.expose.awake`, `com.apple.expose.front.awake`, `com.apple.launchpad.toggle`, `com.apple.appswitcher.awake`. 심볼이 없으면 `Mission Control.app` 을 인자 1·0·2 로, `Apps.app` 을 실행. Application Switcher 는 대체 경로가 없어 실패 안내 |
| Scroll to Top / Bottom | 활성화 + Home / End (`scrollToEdgeMethod = .commandArrow` 면 Cmd+Up / Cmd+Down) |
| Left, Middle, Right Click | 커서 위치에서 해당 버튼 down·up |
| Play/Pause, Next, Previous, Volume Up/Down, Brightness Up/Down | 시스템 보조 키 이벤트(`NX_KEYTYPE_PLAY` 16, `FAST` 19, `REWIND` 20, `SOUND_UP` 0, `SOUND_DOWN` 1, `BRIGHTNESS_UP` 2, `BRIGHTNESS_DOWN` 3) down·up |
| Launch Browser / Launch Finder | `http:` 기본 처리 앱(없으면 Safari) / Finder 실행 |
| Move / Resize, Auto Scroll | 단계 없음(모드 허용 표시) |

앱별 예외(사양 7.2): Safari 는 Open Recently Closed Tab 이 Cmd+Z. 이 액션은 활성화가 없으므로 예외 판정도 커서 아래 앱이 아니라 키를 받는 최전면 앱으로 한다. Mail 의 Refresh 는 Shift+Cmd+N, Preview·Messages(`com.apple.iChat`, `com.apple.MobileSMS`)는 Refresh 없음. Finder 의 Quit 은 AX 로 모든 Finder 창의 닫기 버튼을 누른다(Apple Events 없음). Full Screen 의 키 대체 경로는 Terminal 이 Opt+Cmd+F, Finder 는 없음. Microsoft Word(`com.microsoft.Word`)의 Scroll to Top/Bottom 은 설정과 무관하게 Cmd+Home / Cmd+End.

사용자 액션: 키보드 단축키는 활성화(트랙패드만) + 기록된 가상 키 코드 그대로. 앱 실행은 bundle id 로 찾고 없으면 `앱을 찾을 수 없습니다`. 파일은 없으면 `파일을 찾을 수 없습니다`, `.scpt`·`.scptd`(대소문자 무시)는 `/usr/bin/osascript <경로>` 를 셸 없이 실행하고 종료 코드가 0 이 아니면 stderr 를 붙여 안내한다(아키텍처 2.5, Apple Events entitlement 없음). URL 은 스킴이 있어야 연다.

`holdsPhysicalPress` 제스처(One-Fix-Press Two-Slide)는 단계가 하나라도 있으면 끝에 왼쪽 버튼 업을 합성한다.

권한이 필요한 단계: 활성화, 키·미디어 키·클릭·버튼 업 post, AX 창 조작, Finder 창 닫기, 탭 선택. 필요 없는 단계: Dock 알림, 앱·파일·URL 열기, 스크립트 실행.

합성 입력(`SyntheticInputPoster`)
- 이벤트 원천은 `CGEventSource(stateID: .privateState)` 하나이고 `userData` 를 `0x46475354` 로 정해 모든 합성 이벤트를 표시한다. 미디어 키는 `NSEvent` 로 만들므로 필드를 직접 쓴다. 모두 `.cghidEventTap` 에 post 한다.
- 키 조합은 수정 키(Control, Option, Shift, Command 순)를 플래그를 누적하며 각각 down → 본 키 down·up(전체 플래그) → 수정 키를 역순으로 up 한다(사양 7.2 의 포크 보고). Function 은 플래그만 싣고 fn 키 이벤트는 보내지 않는다(Globe 키 동작을 피하려고).
- 문자 키는 `TISCopyCurrentASCIICapableKeyboardLayoutInputSource` 의 `uchr` 를 Command 수정 상태로 `UCKeyTranslate` 해 그 문자를 내는 키 코드를 고른다(Dvorak, AZERTY, "Dvorak - QWERTY ⌘" 모두 같은 규칙). 매 키 액션마다 다시 계산하므로 자판을 바꿔도 알림 없이 따라간다. 표에 없으면 ANSI 위치를 쓴다.

## 10. 창 조작 (시스템 2)

AX 호출은 모두 MainActor 에서 한다(아키텍처 3절). 직접 만든 앱·창 요소에는 `AXUIElementSetMessagingTimeout(1초)` 를 건다. 시스템 전체 요소는 쓰지 않는다.

- 커서 아래 창: `WindowOwner.ofWindowReceivingClicks(at:)`(3.1절) → 소유자가 자기 프로세스거나 없으면 무시 → 그 앱 요소로 `AXUIElementCopyElementAtPosition`(1초) → 역할이 `AXWindow` 면 그것, 아니면 `AXWindow` 속성. 커서가 자기 설정 창 위면 창 액션과 활성화가 붙은 키 액션은 아무것도 하지 않는다(v0.1.0 과 같음). 메뉴 막대 위에서는 소유자가 Window Server 라 히트 테스트가 바로 실패하고(`kAXErrorCannotComplete`) 활성화가 붙은 키 액션을 생략한다(v0.1.0 은 앱 메뉴 자리에서 최전면 앱에 키를 보냈다. 12절). v0.1.0 은 시스템 전체 요소로 물어 메인 스레드에서 자기 SwiftUI 접근성 갱신을 동기로 다시 불렀고, 기본 시간 제한(약 6초)까지 막힐 수 있었다. 시스템 전체 요소와 "창 소유자 → 앱 요소" 의 결과가 같음은 화면 격자 79개 지점에서 확인했다(플랫폼 노트 i).
- 쓰기 전에 `AXUIElementIsAttributeSettable` 로 확인한다. 프레임 설정은 크기 → 위치 → 크기 순서다(플랫폼 노트 d2).
- 좌표: AX 와 `CGEvent.location` 은 주 화면 왼쪽 위 원점, AppKit 은 주 화면 왼쪽 아래 원점이다. `displayRect(fromAppKitRect:)` 는 `y = 주화면높이 - maxY`, 표시기 위치는 `y = 주화면높이 - y` 로 바꾼다.

Maximize 계열(사양 5.2)
- 목표: 커서가 있는 화면(`NSEvent.mouseLocation`)의 `visibleFrame`. 왼쪽 절반 폭은 내림, 오른쪽은 나머지 폭(홀수 폭도 빈틈 없음).
- 기억(`WindowPlacementMemory`, 창별): 배치 직후 실제로 읽은 프레임을 "배치 프레임" 으로 기록한다. 이미 기록이 있고 현재 프레임이 배치 프레임과 같으면(1pt 허용) 처음 원본을 유지하고, 다르면(사용자가 바꿨으면) 현재 프레임을 새 원본으로 삼는다.
- Un-Maximize: 기록을 꺼내고, 현재 프레임이 배치 프레임과 같을 때만 원본으로 되돌린다. 다르면 기록만 지운다.

Move / Resize(사양 5.1, `WindowManipulator`)
- 시작: 권한 확인 → 커서 위치를 기준점으로 → 커서 아래 창이 그 모드 속성(이동은 `AXPosition`, 크기는 `AXSize`)을 쓸 수 있으면 활성화하고 대상으로 잡는다. 없거나 못 쓰면 `cancel()`. 성공하면 표시기를 띄우고 16ms 간격으로 커서를 추적한다.
- Move: `원점 = 시작 프레임 원점 + (커서 - 기준점)`.
- Resize: 증분식. 커서를 창의 왼쪽·위쪽 가장자리 + 3pt 안으로 묶은 점 `b` 로 `크기 += b - 기준점`, 기준점 = `b`. 커서가 묶였으면 `b` 로 커서 이동 이벤트를 합성한다. 크기를 쓴 뒤 앱이 실제로 받아들인 크기를 다시 읽어 다음 증분의 바탕으로 쓴다(최소 크기 제한 대응). 크기는 1pt 미만으로 요청하지 않는다.
- 모드 전환: 새 모드 속성을 쓸 수 없으면 취소. 쓸 수 있으면 현재 프레임과 커서로 기준을 다시 잡고 표시기를 새 모드로 갱신한다.
- 실패: 위치·크기 쓰기가 실패하면 추적을 멈추고 표시기를 숨긴 뒤 `cancel()` → 엔진의 `.ended` 가 돌아오면 `endWindowManipulation` 은 이미 정리된 상태라 아무것도 하지 않는다.
- 방어: 세션이 없을 때 온 모드 전환·종료·추적은 무시한다.

## 11. 자동 스크롤과 그리기 커서 (시스템 2)

- 자동 스크롤: `.began` 에서 권한을 확인하고(없으면 실패 안내, 세션 없음) 누산기를 만든다. `.changed(verticalPixels:)` 는 소수 나머지를 누적해 0 방향으로 자른 정수 픽셀만 픽셀 단위 스크롤 이벤트로 post 한다(양수 = 콘텐츠 위쪽, CG `wheel1` 양수와 같음). NaN·무한대는 버리고 `Int32` 범위로 자른다. `.ended` 에서 누산기를 버린다. 합성 스크롤은 표시되어 탭이 평가하지 않으므로 엔진의 반대 방향 억제에 걸리지 않는다.
- 그리기 커서(한 손가락): 저장 = `CGEvent(source: nil).location`. 숨김 = `CGDisplayHideCursor`(성공했을 때만 숨김 상태로 기록해 show 와 짝을 맞춘다). 복귀 = 숨겼으면 `CGDisplayShowCursor`, 저장 위치로 커서 이동 이벤트 합성. 커서와 마우스의 연결을 끊는 `CGAssociateMouseAndMouseCursorPosition(0)` 은 쓰지 않았다. 프로세스가 비정상 종료하면 커서가 움직이지 않는 상태로 남을 위험이 있어서다.

## 12. 시스템 2 결정과 근거

- 부작용은 경계 3개(합성 입력, 창, 시스템 명령) 뒤에 두고, 액션의 "무엇을 할지" 는 순수 함수(`ActionPlanner`)로 분리했다. 43개 내장 액션과 앱별 예외를 표로 테스트할 수 있고, 권한이 필요한지 실행 전에 한 번에 판단할 수 있다.
- 권한이 없으면 부분 실행하지 않는다. 권한이 필요한 단계가 하나라도 있으면 전체를 건너뛰고 안내한다(예: Press 제스처의 앱 실행 + 버튼 업).
- Full Screen 은 키보다 AX 를 먼저 쓴다(플랫폼 노트 d2). 사양의 앱별 키 예외(Terminal, Finder)는 키 대체 경로에만 적용된다. AX 로 처리되면 Finder 창도 전체 화면이 된다.
- Select Tab Above Cursor 의 "직전 탭 x 위치와 10pt 이상" 규칙은 Magic Mouse 의 연속 추적용이라 이산 트랙패드 액션에서는 다른 탭을 고른 뒤 같은 탭으로 돌아오는 것을 막는 부작용만 있다. 대신 이미 선택된 탭(`AXValue == 1`)이면 누르지 않는다.
- 다음·이전 곡은 Apple 키보드의 F9·F7 이 보내는 `NX_KEYTYPE_FAST`·`NX_KEYTYPE_REWIND` 를 쓴다(`NEXT`·`PREVIOUS` 가 아님). 실기 확인 전 결정이다.
- Messages 는 현재 bundle id 인 `com.apple.MobileSMS` 를 사양의 iChat 과 함께 Refresh 예외에 넣었다.
- 창 활성화는 `NSRunningApplication.activate` 대신 AX(`AXRaise`, `AXFrontmost`)를 쓴다. macOS 14 이후 협력적 활성화 때문에 백그라운드 앱의 `activate` 요청은 무시될 수 있다.
- 활성화에 실패하면 액션 전체를 건너뛴다(3단계 리뷰). 보내지 않는 쪽의 손실(제스처가 아무 일도 하지 않음)이 잘못된 앱에 Cmd+Q·Cmd+W 를 보내는 손실보다 작다. 실패는 info 로그로만 남기고 안내는 띄우지 않는다.
- 스크립트는 `Process` 를 전역 큐에서 실행하고 stderr 를 끝까지 읽은 뒤 기다린다(파이프 버퍼가 차서 멈추지 않게). MainActor 는 기다리지 않는다.
- `GestureActionPerforming.perform` 에 `options: ActionOptions` 를 더했다. Scroll to Top/Bottom 이 설정을 알아야 하고, 런타임이 설정을 이미 가지고 있다. 이 프로토콜은 `Sources/Tools/Gestures/Core/System` 내부 경계라 동결 계약이 아니다.
- 시스템 1 의 대역 `StubSystemEffects` 와 `SystemEffects.stubbed()` 는 쓰이지 않게 되어 지웠다.
- 메뉴 막대 위는 커서 앱 `.unknown`, 활성화 실패로 처리한다(2026-12-13). 27.2 의 메뉴 막대는 앱 메뉴와 모든 상태 항목이 Window Server 소유 창 하나라 창 서버로는 어느 앱 자리인지 모른다. 최전면 앱으로 보면 다른 앱 상태 항목 위에서 Quit·Close Tab 이 최전면 앱에 가고, 시스템 전체 요소로 물으면 FourGesture 상태 항목 위에서 자기 프로세스로 들어간다. 그래서 앱 메뉴 자리에서 키를 보내지 않는 손실을 받아들였다.
