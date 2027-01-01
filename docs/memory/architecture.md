# FourGesture 아키텍처와 모듈 계약

작성일 2026-12-12. 같은 날 계약 검토 결과, 3단계 통합(개정 3), 3단계 리뷰 수정(개정 4)을, 2026-12-13 에 기본 바인딩 제거와 프리셋(개정 5), 설정 창 충돌 수정(개정 6)을 반영했다(이력은 9.1 절). 2단계(엔진, 시스템, UI, 배포 병렬 구현) 동안 이 문서의 계약은 동결되었고, 7절과 8절의 병렬 작업·동결 규칙은 2단계 한정이다. 근거 문서는 `docs/memory/jitouch-trackpad-spec.md`(이하 사양)와 `docs/memory/platform-notes.md`(이하 플랫폼 노트)다.

## 1. 모듈 구조와 의존 방향

| 모듈 | 위치 | 의존 | 내용 |
| --- | --- | --- | --- |
| GestureCore | `Packages/GestureKit/Sources/GestureCore` | Foundation | 계약 타입만 둔다. 터치 입력, 제스처 카탈로그, 이벤트, 물리 입력 협업, 액션, 설정, 인식기 프로토콜 |
| GestureEngine | `Packages/GestureKit/Sources/GestureEngine` | GestureCore | 인식기 구현. 앱이 쓰는 `TrackpadGestureRecognizer`, 테스트 헬퍼 `TouchFrameScript`(테스트 타깃이 앱 바이너리의 심볼로 링크하므로 제품에 들어 있다. 분리는 `integration-notes.md` 10절) |
| FourGesture 앱 | `Sources/` | GestureCore, GestureEngine | 메뉴 막대 앱. `Sources/Tools/Gestures/Core` 는 시스템 계층, `Sources/App`·`Sources/Tools/Gestures/Features` 는 UI |
| 앱 서비스 계약 | `Sources/Tools/Gestures/Core/Contracts` | GestureCore, Foundation, Observation | 시스템과 UI 사이의 `@MainActor` 프로토콜과 상태 타입 |

의존 방향
- `Sources/App` 과 `Sources/Tools/Gestures/Features` 는 같은 앱 모듈 안의 UI 다. `Sources/App` 이 앱을 조립하고 `Sources/Tools/Gestures/Features` 의 뷰로 메뉴와 설정 창을 만든다. `Sources/Tools/Gestures/Features` 의 뷰는 `Sources/App` 의 `AppModel` 을 환경 값(`@Environment(AppModel.self)`)으로 읽고, 미리보기는 `Sources/App/Preview` 의 대역을 쓴다. 그래서 두 폴더는 서로를 참조한다.
- 두 UI 폴더는 `Sources/Tools/Gestures/Core` 의 앱 서비스 계약(`Sources/Tools/Gestures/Core/Contracts`)과 상태 타입에 의존한다. `Sources/Tools/Gestures/Core` 는 `Sources/App`·`Sources/Tools/Gestures/Features` 를 모른다. UI 가 구현해 시스템에 넘기는 `GestureFeedbackPresenting` 도 `Contracts` 의 프로토콜로만 오가므로 시스템이 UI 타입을 직접 참조하지 않는다.
- `Sources/Tools/Gestures/Core` 는 GestureCore 의 `GestureRecognizer` 프로토콜만 알고 GestureEngine 을 import 하지 않는다. GestureEngine 은 GestureCore 만 안다. GestureCore 와 GestureEngine 은 AppKit, CoreGraphics, IOKit 을 import 하지 않는다.

앱 타깃은 `GestureCore` 와 `GestureEngine` product 를 링크한다(3단계 통합에서 `project.yml` 에 추가). `GestureEngine` 을 import 하는 곳은 앱 조립(`Sources/App/AppDelegate.swift`, `GestureRuntime(presenter:) { TrackpadGestureRecognizer(configuration: $0) }`)과 테스트뿐이다.

## 2. 계약 타입

### 2.1 터치 입력 (`Touch/`)

| 타입 | 의미 |
| --- | --- |
| `TouchPoint` | 정규화 표면 좌표. `(0, 0)` 은 사용자가 보는 트랙패드의 왼쪽 아래, `(1, 1)` 은 오른쪽 위. x 는 오른쪽, y 는 사용자에게서 멀어지는 방향(위)으로 커진다. 종횡비 보정 없음: x 1 단위 = 물리 폭 전체, y 1 단위 = 물리 높이 전체. 가장자리에서 0~1 을 약간 벗어날 수 있다 |
| `TouchVelocity` | 같은 축의 정규화 단위/초 |
| `TouchPhase` | 기기 추적 단계 8가지. `isInContact` 는 `makeTouch`·`touching`·`breakTouch` (사양 2절 전처리 3번) |
| `TouchContact` | `id` = 기기가 준 경로 번호(pathIndex). 같은 기기에서 닿은 순간부터 뗄 때까지 유지되고 이후 재사용될 수 있다. 기기 간 식별은 `(TouchFrame.deviceID, id)`. `size` = 기기 보고 접촉 크기(zTotal, 단위 없음). `angle` 라디안, `majorAxis`·`minorAxis` 기기 단위 |
| `TouchFrame` | 한 기기의 한 순간. `timestamp` 는 `ProcessInfo.processInfo.systemUptime` 시계의 초. `sequenceNumber` 는 기기 프레임 번호. `surface` 는 물리 크기(없으면 `nil`). `contacts` 는 기기가 보고한 레코드를 거르지 않고 모두 담는다 |
| `TouchDeviceID` | `MTDeviceGetDeviceID` 값(UInt64) |
| `TouchSurface` | 물리 폭·높이 mm. `MTDeviceGetSensorSurfaceDimensions` 의 1/100 mm 값을 100 으로 나눈다(내장 15600x9600 → 156x96) |

손가락 수 규칙(엔진과 시스템 공통): 한 프레임의 손가락 수는 `isInContact` 인 접촉 수다. 즉 원시 상태 3(MakeTouch)·4(Touching)·5(BreakTouch)를 센다. 엄지·손바닥 필터는 엔진 안의 판정이고 이 정의를 바꾸지 않는다.

시스템 계층(브리지)의 의무
- MultitouchSupport 원시 값을 위 표준으로 바꿔서 넘긴다. 원시 좌표의 y 방향과 범위, 상태 번호 순서는 플랫폼 노트 미검증 1번이다. 프로브로 실기 확인한 뒤 변환식을 정하고, 엔진은 표준 좌표만 가정한다.
- 원시 레코드를 상태로 거르지 않고 모두 `TouchFrame.contacts` 에 넣는다. 특히 상태 5(BreakTouch)를 빼면 손가락 수 전환이 한 프레임 어긋난다.
- 모든 기기의 프레임을 빠짐없이 넘긴다. 특히 마지막 손가락이 떨어진 뒤 기기가 보내는 빈 프레임(접촉 없는 프레임)을 거르지 않는다. 엔진은 다른 기기가 입력을 쥐고 있는 동안 닿은 기기를 그 기기의 빈 프레임이 올 때까지 무시하므로, 빈 프레임이 빠지면 그 기기는 `reset()` 까지 무시된다.
- 기기 목록을 다시 만들 때(깨우기, 세션 복귀, 핫플러그)는 매번 `reset()` 을 부른다. 빈 프레임 없이 사라진 기기의 소유와 무시 기록을 엔진에서 지우기 위해서다.
- 시계: 모든 타임스탬프(프레임, 클릭, 스크롤, `advance(to:)`, `cancelWindowManipulation(at:)`)는 `systemUptime` 시계의 초다.
  - 프레임: MT 콜백 timestamp 가 `systemUptime` 과 같은 시계인지 프로브로 확인한다. 같으면 그 값을, 다르면 콜백 진입 시각의 `systemUptime` 을 쓴다.
  - 클릭·스크롤: CGEvent timestamp 를 쓰지 않고 이벤트 탭 콜백 진입 시각의 `systemUptime` 을 쓴다. CGEvent timestamp 는 문서상 나노초이지만 Apple Silicon 에서 mach 단위라는 보고가 있고, 이 Mac 의 timebase 는 125/3 이라 나노초로 가정하면 약 24배 어긋난다.
  - 단조 보정은 파이프라인이 한다(2.7 절).
- 원시 레코드 포인터는 콜백 밖으로 내보내지 않고 `TouchFrame` 값으로 복사한다.

실기 녹화와 재생
- 모든 터치 타입이 `Codable` 이므로 실기 프레임을 `[TouchFrame]` JSON(기본 `JSONEncoder` 형식)으로 녹화해 엔진 테스트에서 재생한다.
- 파일은 `Packages/GestureKit/Tests/GestureEngineTests/Fixtures/<제스처-이름>.json` 에 둔다. 테스트 타깃이 `resources: [.copy("Fixtures")]` 를 선언하므로 `Bundle.module.url(forResource:withExtension:subdirectory: "Fixtures")` 로 읽는다. 형식 견본은 `one-finger-tap.json` 이고 `TouchFrameFixtureTests` 가 `TouchFrameScript` 출력과 대조한다.

### 2.2 제스처 카탈로그 (`Catalog/`)

- `TrackpadGesture` 32개. raw value 는 저장되므로 바꾸지 않는다. 메타데이터: `family`(oneFix, twoFix, threeFinger, fourFinger, sequentialTouch, sideScroll), `fingerCount`, `kind`, `requiredAction`, `holdsPhysicalPress`.
- `CharacterGesture` 39개(I 를 뺀 알파벳 25개 + 방향 획 14개). `isLetter`.
- `GestureID` = `.trackpad(TrackpadGesture)` 또는 `.character(CharacterGesture)`. raw value 는 `trackpad.<이름>`, `character.<이름>`. `kind`, `applicationScope`(트랙패드는 커서 아래 앱, 문자는 최전면 앱). `allCases` 71개.
- `GestureKind`: `discrete`(이벤트 한 번, 일부는 같은 터치에서 반복), `continuous`(모드 진입: One-Fix One-Slide, 좌우 Side Scroll), `physicalClick`(Three/Four-Finger Click).

### 2.3 제스처 이벤트 (`Events/GestureEvent.swift`)

| 이벤트 | 시작 | 변화량 | 종료 |
| --- | --- | --- | --- |
| `.discrete(GestureID)` | 발동 한 번 | 없음 | 없음 |
| `.windowManipulation` | `.began(move 또는 resize)` | `.modeChanged(mode)` (두 손가락 탭 전환). 창 이동량은 커서에서 시스템이 계산 | `.ended` |
| `.autoScroll` | `.began(SideScrollEdge)` | `.changed(verticalPixels:)` 양수 = 콘텐츠 위쪽으로 스크롤 | `.ended` |
| `.characterDrawing` | `.began(method, path:)` | `.extended(point)`, `.hinted(문자 또는 nil)`, `.hintCleared` | `.ended(문자 또는 nil)`, `.cancelled` |

- 한 호출이 돌려준 배열은 순서가 있다. 문자 x 를 인식하면 `.characterDrawing(.ended(x))` 가 오고, x 가 `availableGestures` 에 있을 때만 바로 뒤에 `.discrete(.character(x))` 가 온다. x 가 없으면 `.ended(x)` 만 오고 액션은 없다. `.ended(nil)` 만 인식 실패(`?`)다.
- Three/Four-Finger Click 은 `GestureEvent` 로 오지 않고 `ClickAssessment.clickGesture` 로만 온다.
- 짝 규칙(엔진 의무): 연속 이벤트는 `.began` 하나 뒤에 종료 이벤트(`.ended`, 그리기는 `.ended` 또는 `.cancelled`)가 정확히 하나 온다. `.began` 없이 중간·종료 이벤트를 내지 않는다. 예: 모드 진입 슬라이드는 끝났지만 아직 `.windowManipulation(.began)` 을 내기 전에 클릭이 오면, 엔진은 대기 중인 모드를 조용히 버리고 클릭을 `.suppress` 하며 이벤트를 내지 않는다. 같은 대기 중에 손가락이 0개가 되어도(두 손가락을 함께 뗌) 대기 중인 모드를 조용히 버린다.
- 시점(엔진 의무)
  - `.windowManipulation(.began)` 은 진입 슬라이드 후 손가락이 하나만 남은 첫 프레임에서 낸다(사양 5.1 "대상 창 결정"). 그 전에 필터 후 손가락이 0개가 되면 대기 모드를 버리고 `.began` 을 내지 않는다(3단계 결정, `engine-review.md` 10절 4번).
  - `.autoScroll(.changed)` 는 타임스탬프 기준 10ms 이상 간격으로 낸다(사양 3.6).
  - `.characterDrawing(.began)` 은 방식마다 다르다. 두 손가락 방식은 검증(구간 5개)을 통과한 뒤 그때까지의 경로와 함께 낸다(사양 6.1). 한 손가락 방식은 시작 동작이 성립한 순간(둘째 손가락이 떨어져 손가락이 1개가 된 프레임) `path: []` 로 바로 내고, 같은 호출에서 바로 뒤에 시작점 `.extended(point)` 를 낸다. 남은 손가락이 커서를 움직이기 전에 시스템이 커서 위치를 저장해야 하기 때문이다.
  - `.hinted` 는 입력이 0.3초 멈춘 시점에 `nextDeadline` 으로 낸다.

### 2.4 물리 입력 협업 (`Events/PhysicalInput.swift`)

N 손가락 클릭은 이벤트 탭이 잡은 클릭 시점과 엔진의 터치 상태가 만나는 지점이다.

- 이벤트 탭은 `leftMouseDown`/`rightMouseDown` 을 받으면 같은 직렬 컨텍스트(Mutex)에서 `buttonDown(PhysicalClick)` 을 동기 호출하고 `ClickAssessment` 를 받는다. up 은 `buttonUp` 으로 알린다. dragged 는 엔진에 보내지 않는다.
- `ClickAssessment` 처리 규칙(시스템 의무)
  1. `events` 는 `disposition` 과 무관하게 항상 순서 채널로 보낸다. 클릭이 일으킨 종료(창 이동 종료, 그리기 취소)뿐 아니라 클릭 시각에 정산된 판정(미뤄 둔 Four-Finger Tap 확인 등)도 들어 있어 `.pass` 와 함께 올 수 있다. `TouchPipeline.buttonDown` 이 결정을 내리기 전에 잠금 안에서 보낸다.
  2. `disposition == .suppress` 이면 down 을 버리고, 짝이 되는 dragged·up 도 버린다.
  3. 아니고 `clickGesture` 가 있으면 커서 아래 앱 기준으로 액션을 해석한다. 해석은 파이프라인 잠금 안의 스냅샷(`GestureSettings` 와 마지막 `configure` 때의 커서 아래 bundle id)만 쓴다. 탭 스레드는 AX 조회도 MainActor 호출도 하지 않는다. AX 조회는 다른 프로세스와의 IPC 라 오래 막힐 수 있고, 그러면 시스템이 `tapDisabledByTimeout` 으로 탭을 끈다. `BuiltInAction.clickConversion` 이 있는 액션(Left·Middle·Right Click, Open Link in New Tab)은 down·dragged·up 을 제자리에서 바꾼다(플랫폼 노트 d3). 그 밖의 액션은 셋을 버리고 액션을 3절의 순서 채널로 넘긴다. 해석 결과가 없거나 `.none` 이면 통과시킨다.
  4. 그 외에는 통과.
- 엔진 의무: `clickGesture` 는 버튼이 내려갈 때 필터 후 손가락이 정확히 3개 또는 4개면 바인딩과 무관하게 채운다. 이 클릭이 있었던 터치에서는 Three/Four-Finger Tap 을 내지 않는다. 물리 버튼 눌림 상태(One-Fix-Press 변형, One-Fix One-Slide 취소, 그리기 시작 조건)는 `buttonDown`/`buttonUp` 으로만 안다. One-Fix 탭 대기 중 마우스 다운 억제는 사양 4절의 좁힌 범위(대기 중이거나 방금 발동)로 하고, 왼쪽 버튼에만 적용한다. 오른쪽(보조)·가운데 버튼은 통과한다.
- 스크롤: 이벤트 탭은 실제 스크롤마다 `assessScroll(ScrollSample)` 을 호출한다. 엔진은 자동 스크롤과 반대이거나 0 인 스크롤, 세 손가락 스와이프 중의 연속 스크롤(`ScrollSample.isContinuous`)을 `.suppress` 로 돌려준다. "세 손가락 스와이프 중" 은 마지막 프레임의 필터 후 손가락이 정확히 3개이고 Three-Swipe 네 방향 중 하나라도 `availableGestures` 에 있는 것이다. 휠 스크롤(`isContinuous == false`)은 이 규칙으로 막지 않는다(3단계 결정, `engine-review.md` 10절 7번). N 손가락 클릭을 가운데 클릭으로 바꾸는 동안의 스크롤 억제는 변환을 아는 시스템이 직접 한다.
- FourGesture 가 직접 post 한 합성 이벤트는 엔진에 보고하지 않는다(이벤트 user data 필드로 표시해 거른다).

### 2.5 액션 (`Actions/`)

- `GestureAction`: `.none`(명시적으로 아무것도 안 함, 전역 바인딩을 가림), `.builtIn(BuiltInAction)`, `.keyboardShortcut(KeyboardShortcut)`, `.launchApplication(ApplicationIdentity)`, `.openFile(path:)`, `.openURL(String)`. 합성 `Codable` 로 저장하므로 case 이름과 레이블을 바꾸지 않는다. JSON 모양은 `{"builtIn":{"_0":"middleClick"}}`, `{"none":{}}` 이고 테스트가 고정한다.
- `.openFile`: 파일·폴더를 기본 앱으로 연다. `.scpt`·`.scptd` 는 `/usr/bin/osascript` 로 실행한다. FourGesture 는 Apple Events entitlement 와 `NSAppleEventsUsageDescription` 을 두지 않으므로(플랫폼 노트 g, 9절), 다른 앱을 제어하는 스크립트는 시스템이 거부할 수 있다(-1743 예상, 미검증). 실패는 `presentActionFailure` 로 알린다.
- `isAllowed(for:)`: 모드 제스처(One-Fix One-Slide, Side Scroll)는 자기 모드 액션과 `.none` 만, 나머지 제스처는 모드 액션을 받지 않는다.
- `BuiltInAction` 43개. `allCases` 가 메뉴 순서다. `category`, `isModeAction`, `clickConversion`, `isOfferedForCharacterGestures`(문자용 메뉴에서 탭 이동, 링크, 스크롤, 클릭을 뺀다. 사양 7.1).
- `KeyboardShortcut`: `keyCode`(가상 키 코드 `kVK_*`), `modifiers`(`KeyModifiers`: shift, control, option, command, function), `keyLabel`(녹화 시 표시 문자열).
- `ApplicationIdentity`: bundle id 와 표시 이름. 설치되지 않은 앱도 이름을 유지한다.

### 2.6 설정 (`Settings/`)

- `GestureSettings` 가 저장 단위 전체다. `schemaVersion`(현재 1)은 이후 마이그레이션용이다.
- 디코드는 관대하다(`Settings/LenientDecoding.swift`). 저장 형식은 그대로다.
  - 필드가 없거나 `null` 이거나 디코드할 수 없으면 그 필드만 기본값이다(빈 `{}` = 기본값). 하위 구조체(`RecognitionParameters`, `CharacterRecognitionSettings`, `ActionOptions`, `AppPreferences`)도 필드 단위로 같다.
  - 바인딩 표에서 모르는 제스처 키, 디코드할 수 없는 바인딩(모르는 `GestureAction` case, 모르는 `BuiltInAction` 값 등)은 그 항목만 버린다. 앱 정체성(`application`)이 없거나 깨진 앱 항목은 그 앱 항목만 버린다. 같은 bundle id 의 앱 항목이 여럿이면 첫 항목만 남긴다(해석과 편집이 쓰는 항목이고, UI 는 같은 앱을 두 번 넣지 않는다. 2026-12-13 프리셋 리뷰에서 추가).
  - 최상위가 JSON 객체가 아닐 때만 throw 한다.
- `JSONSettingsStore` 의무(시스템): 파일을 읽지 못하면(throw 또는 I/O 오류) 원본을 `settings.json.unreadable-<날짜시각>` 처럼 옆에 백업한 뒤 기본값으로 시작한다. 읽지 못한 파일을 그대로 덮어쓰지 않는다.
- 필드: `isEnabled`(전체), `isTrackpadEnabled`(트랙패드), `recognition`(`RecognitionParameters`: `tapDuration` 0.25초 0.10~0.40, `sensitivity` 4.6666 4~10, `handedness`, `indexRingDistance` 0.33 0.10~0.45. 생성·디코드 때 범위로 자른다), `characterRecognition`(`isEnabled` 꺼짐, `isOneFingerDrawingEnabled` 꺼짐, `isTwoFingerDrawingEnabled` 켜짐, `showsStrokes` 켜짐), `trackpadBindings`, `characterBindings`, `actionOptions`(`scrollToEdgeMethod`: Home/End 기본, Cmd+화살표), `preferences`(`showsMenuBarIcon`, `logLevel`, `launchAtLogin` 미러).
- `GestureBindingTable<Gesture>`: `global`("All Applications") + 순서 있는 `applications`. `ApplicationGestureBindings` 는 앱 정체성, 제스처별 `GestureBinding`(액션 + 켜기 체크박스), `unassignedGestures`("All Unassigned Gestures" 항목, 켜기 체크박스)를 가진다. 키가 제스처이므로 한 앱 안에서 같은 제스처는 한 번만 정의된다. 앱 행 체크박스는 저장 값이 아니라 하위 체크박스에서 UI 가 계산한다(전체·일부·없음).
- 우선 규칙 `resolvedAction(for:in:)` (사양 8.3)
  1. 그 앱 항목에 제스처가 있고 켜져 있으면 그 액션.
  2. 아니면 그 앱의 unassigned 항목이 켜져 있으면 `.none`.
  3. 아니면 전역 항목이 켜져 있으면 그 액션.
  4. 아니면 `nil`(바인딩 없음). 전역의 unassigned 항목은 존재하지 않는다.
- `GestureSettings.resolvedAction(for:cursorBundleIdentifier:frontmostBundleIdentifier:)` 는 `GestureID.applicationScope` 로 앱을 고른다. `availableGestures(...)` 는 해석 결과가 `nil`·`.none` 이 아니고 `isAllowed` 인 제스처 집합이다.
- 기본 바인딩은 없다(2026-12-13 사용자 결정, 개정 5). `GestureSettings()`·`.defaults`, 바인딩 필드가 없거나 읽을 수 없는 파일의 두 바인딩 표는 빈 표(`GestureBindingTable()`)다. 이미 저장된 바인딩은 그대로 읽는다. UI 의 탭별 처리: 인식 탭 "기본값 복원" 은 `RecognitionParameters.defaults` 를 대입하고, 제스처·문자 탭 "모두 지우기" 는 그 탭의 바인딩 표를 빈 표로 바꾼다. `ActionOptions`·`CharacterRecognitionSettings` 를 되돌리는 동작은 없다.
- 프리셋 `GestureBindingPreset`(`Settings/GestureBindingPreset.swift`): 트랙패드·문자 바인딩 표 두 개(모든 앱, 앱별 항목, 켜기 체크박스, unassigned 항목 포함)만 담는 순수 값이다. 인식 파라미터, 문자 인식 옵션, `ActionOptions`, `AppPreferences` 는 넣지 않는다.
  - 저장 형식: 최상위 객체에 `format`(`formatIdentifier` = `com.bhs.fourgesture.binding-preset`), `formatVersion`(현재 1), `trackpadBindings`, `characterBindings`. 표의 JSON 모양은 설정 파일과 같다. `encodedData()` 는 들여쓰기·정렬된 키·`/` 를 이스케이프하지 않는 JSON 이다.
  - 디코드: 최상위가 JSON 객체가 아니거나, `format` 이 다르거나, `formatVersion` 이 정수가 아니면 `GestureBindingPresetError.notAPreset`, `formatVersion` 이 현재보다 크면 `.newerFormatVersion` 이다. 나머지는 설정과 같은 관대한 규칙이다(표가 없으면 빈 표, 모르는 제스처·액션·정체성 없는 앱 항목은 그 항목만 버림, 같은 bundle id 의 앱 항목이 여럿이면 첫 항목만 남김). 더 새로운 형식을 거부하는 것은 가져오기가 현재 바인딩 전체를 바꾸기 때문이다. 제스처·액션 추가처럼 관대한 디코드로 읽히는 변경은 버전을 올리지 않는다.
  - `decode(from:)` 은 프리셋과 함께 `droppedEntryCount`(데이터에 있던 바인딩·앱 항목 수 - 읽어 낸 수)를 돌려준다. 정체성이 없거나 앞 항목과 bundle id 가 같아 버린 앱 항목은 그 항목 1개와 안의 바인딩 수를 더해 센다. unassigned 항목은 세지 않는다.
  - `GestureSettings.bindingPreset`: 두 표를 프리셋으로 읽고, 대입하면 두 표만 바꾼다. 앱의 가져오기는 `AppModel.settings.bindingPreset` 에 대입해 일반 설정 변경과 같은 저장·적용 경로를 탄다.
  - 파일 읽기(크기 상한 4 MiB, 넘으면 읽지 않음), 확인 대화상자, 사용자 동작 경고는 앱(`Sources/Tools/Gestures/Features/Presets`)이 맡는다(`ui-design.md` 2.4).

### 2.7 인식기 프로토콜 (`Recognition/`)

`GestureRecognizer: Sendable`

| 요구 사항 | 호출 시점과 의미 |
| --- | --- |
| `init(configuration:)` | 파이프라인 생성 |
| `configure(_:) -> [GestureEvent]` | 설정, 커서 아래 앱, 최전면 앱이 바뀔 때. 아래 "구성 변경" 규칙 |
| `process(_ frame:) -> [GestureEvent]` | MT 콜백마다 |
| `advance(to:) -> [GestureEvent]` | 프레임 없이 시간이 흘러야 할 때. `nextDeadline` 시각에 시스템이 호출한다. timestamp 가 직전에 본 값보다 늦지 않으면 아무것도 하지 않는다 |
| `nextDeadline: TimeInterval?` | 다음 시간 판정 시각. Four-Finger Tap 의 T/2 확인, 문자 힌트 0.3초 등. `nil` 이 아니면 직전에 본 timestamp 보다 늦다. `assessScroll` 을 뺀 모든 호출은 timestamp 가 이 시각 이상이면 먼저 이 판정을 끝낸다 |
| `buttonDown(_:) -> ClickAssessment`, `buttonUp(_:) -> [GestureEvent]` | 이벤트 탭 |
| `assessScroll(_:) -> InputDisposition` | 이벤트 탭. 이벤트를 돌려줄 수 없으므로 기한을 정산하지 않고, 인식기의 "직전에 본 timestamp"(`advance` 와 `nextDeadline` 의 기준)에도 영향을 주지 않는다 |
| `cancelWindowManipulation(at:) -> [GestureEvent]` | 시스템이 대상 창을 못 찾거나 크기 조절이 실패했을 때 |
| `reset() -> [GestureEvent]` | 잠자기, 기기 목록 재생성(매번), 세션 비활성, 트랙패드 끔 |

- 결정성: 값 타입이고 잠금, I/O, 시계 읽기가 없다. 출력은 호출 순서와 넘긴 타임스탬프로만 정해진다.
- 타임스탬프 단조성
  - 기기별 MT 스레드, 이벤트 탭 스레드, 타이머가 도착 순서대로 Mutex 에 들어오므로 원시 timestamp 는 서로 섞인다(두 기기의 프레임, 탭 전달 지연, 늦게 도착한 `advance`).
  - 파이프라인(시스템)이 Mutex 안에서 모든 호출의 timestamp 를 `max(t, 직전에 넘긴 t)` 로 clamp 한 뒤 인식기를 호출한다. 그래서 인식기가 보는 timestamp 는 줄어들지 않고, 같은 값이 연달아 오는 것은 정상이다. 파이프라인은 스크롤 timestamp 도 clamp 하므로 파이프라인의 최신 값은 스크롤로 앞당겨질 수 있지만, 인식기의 최신 값은 스크롤로 움직이지 않는다.
  - 인식기는 어느 호출도 timestamp 때문에 버리거나 no-op 으로 처리하지 않는다. 특히 `buttonDown`, `buttonUp`, `assessScroll`, `cancelWindowManipulation` 은 항상 정상 처리한다. 예외는 `advance(to:)` 하나로, 직전 값 이하이면 no-op 이다.
- 직렬성: 모든 요구 사항은 한 직렬 컨텍스트(파이프라인의 `Mutex`)에서 호출된다. 어느 스레드에서 호출될지는 정하지 않는다. 이벤트 탭이 결과를 기다리므로 호출당 처리는 손가락 수에 비례하는 짧은 시간이어야 한다.
- 구성 변경
  - `availableGestures` 는 연속 제스처의 진입만 막는다. 엔진은 집합에 One-Fix One-Slide 가 없으면 창 이동 모드에, 해당 Side Scroll 이 없으면 자동 스크롤에 들어가지 않는다. 진행 중인 모드는 집합이 바뀌어도 계속된다. 시스템은 커서 아래 앱이 바뀔 때마다 재구성하고, Move/Resize 중에는 사용자가 손가락을 뗐다 다시 대므로 그 순간 커서가 Dock·메뉴 막대나 All Unassigned 가 켜진 앱 위에 있을 수 있기 때문이다(사양 3.2, 5.1 은 진입 시점에만 바인딩을 본다). 이산 제스처의 판정 생략·우선순위 조정에는 집합을 써도 된다.
  - `configure` 가 진행 중인 모드·자동 스크롤·그리기를 끝내는 경우는 `isEnabled` 가 `false` 가 될 때뿐이다. 그리기는 추가로 `characterRecognition.isEnabled` 가 꺼지거나 진행 중인 그리기 방식(`isOneFingerDrawingEnabled`, `isTwoFingerDrawingEnabled`)이 꺼질 때도 끝난다(`.cancelled`). 끝낸 제스처의 종료 이벤트를 돌려준다.
- `GestureRecognizerConfiguration`: `isEnabled`(= `isEnabled && isTrackpadEnabled`), `parameters`, `characterRecognition`, `availableGestures`. `init(settings:cursorBundleIdentifier:frontmostBundleIdentifier:)` 로 만든다. 시스템은 맥락 규칙으로 집합을 줄인다: 커서가 Finder 창 빈 영역(AXScrollArea)이면 One-Fix One-Slide 제거, 커서 아래 앱이 Safari·Firefox 면 Three-Swipe-Left/Right 제거(사양 3.2, 3.4).
- 엔진 트랙이 2단계에서 반드시 둘 테스트(계약 의미 확인용)
  1. 마지막 프레임과 같은 timestamp 의 `buttonDown` 이 정상 처리된다(예: 창 이동 모드 중이면 `.suppress` + `.windowManipulation(.ended)`).
  2. 직전 이하 timestamp 의 `advance(to:)` 는 이벤트도 상태 변화(`nextDeadline` 포함)도 없다.
  3. 모드 진입 슬라이드 뒤 첫 한 손가락 프레임 전에 클릭이 오면 `.suppress` 이고 이벤트가 없다(짝 규칙).
  4. 창 이동 모드 중 `availableGestures` 에서 One-Fix One-Slide 를 뺀 `configure` 는 이벤트가 없고 모드가 유지된다. `isEnabled = false` 인 `configure` 는 `.windowManipulation(.ended)` 를 돌려준다.
  5. 한 손가락 그리기는 시작 동작이 성립한 프레임에서 `.characterDrawing(.began(.oneFinger, path: []))` 를 낸다.

### 2.8 앱 서비스 계약 (`Sources/Tools/Gestures/Core/Contracts`)

모두 `@MainActor` 다. 시스템 트랙이 구현하고 UI 가 소비한다. 단 `GestureFeedbackPresenting` 은 UI 가 구현하고 시스템이 호출한다.

| 계약 | 요구 사항 |
| --- | --- |
| `SettingsPersisting` | `load()`, `save(_:)`(합쳐서 저장 가능), `flush()` |
| `GestureRuntimeControlling: Observable` | `status: GestureRuntimeStatus`, `systemGestureConflicts`, `start(with:)`, `apply(_:)`, `stop()`, `touchFrames() -> AsyncStream<TouchFrame>`(검지·약지 간격 자동 설정용), `openTrackpadSettings()` |
| `AccessibilityPermissionControlling: Observable` | `state`, `refresh()`, `requestAccess()`(사용자 버튼에서만), `openSystemSettings()` |
| `LaunchAtLoginControlling: Observable` | `state: LaunchAtLoginState`, `lastErrorMessage`, `setEnabled(_:)`, `refresh()`, `openSystemSettings()` |
| `GestureFeedbackPresenting` | `present(CharacterDrawingEvent)`, `showWindowManipulation(_:at:)`, `moveWindowManipulationIndicator(to:)`, `hideWindowManipulation()`, `presentActionFailure(_:)`. 위치는 AppKit 전역 화면 좌표(`NSEvent.mouseLocation` 과 같은 공간) |
| `AppServices` | 위 네 서비스(설정, 런타임, 권한, 로그인 항목)의 묶음 |

- 권한과 이벤트 탭 수명: `GestureRuntime` 이 `start(with:)` 이후 `AXIsProcessTrusted()` 를 직접 감시한다(1초 간격, 앱 활성화 때). 탭은 권한이 있고, 인식이 켜져 있고(`isEnabled && isTrackpadEnabled`), 트랙패드가 1개 이상일 때만 둔다. 조건이 깨지면 즉시 `tapEnable(false)` + `CFMachPortInvalidate` 로 없앤다(플랫폼 노트 b3). 탭이 있는 동안에는 `EventTap` 이 MainActor 와 무관한 utility 큐에서도 1초마다 권한을 읽어, 권한이 사라지면 그 자리에서 탭을 없앤다(MainActor 가 AX 호출로 막혀도 제거가 늦어지지 않게). 결과는 `status.isEventTapActive` 로 알린다. `AppModel` 은 권한 때문에 `start` 를 다시 부르지 않는다. `AccessibilityPermissionMonitor` 는 UI 표시용으로 따로 같은 값을 `refresh()` 이후 1초마다 읽는다.
- `touchFrames()`: `start(with:)` 와 `stop()` 사이에는 인식 활성 여부(`isEnabled`, `isTrackpadEnabled`)와 무관하게 프레임을 보낸다. 스트림을 읽는 동안 런타임은 기기를 켜 둔다. Auto Set 보정 중에는 두 손가락 탭이 One-Fix 탭을 일으키므로 UI 가 인식을 끈 저장하지 않은 사본을 `apply` 하고, 끝나면 저장된 설정을 다시 `apply` 한다. 사양처럼 간격을 1.0 으로 올리는 방법은 0.45 상한 때문에 쓸 수 없다.
- `present(_:)`: UI 는 `.began` 을 받은 순간 커서가 있는 화면(`NSEvent.mouseLocation`)을 골라 그리기가 끝날 때까지 그 화면에 오버레이를 둔다. 시스템은 커서를 숨기거나 옮기기 전에 `present(.began)` 을 호출한다(4절 5번).
- `MultitouchAvailability.framesNotReceived`: 기기는 동작 중인데 트랙패드를 쓰는 정황(예: 연속 스크롤 이벤트, 트랙패드 출처의 마우스 이동)이 있는데도 프레임이 오지 않는 상태다. 입력 모니터링 권한이 프레임을 막는 경우를 위한 중립 상태다(플랫폼 노트 b2, 미검증 2번). 판정 방법은 시스템 트랙이 실기 프로브로 정한다. 입력 모니터링이 필요하다고 확인되어 설정 화면 열기 같은 동작이 더 필요하면 3단계에서 계약에 추가한다.

상태 타입: `AccessibilityPermissionState`, `LaunchAtLoginState`(`isOn` = enabled 또는 requiresApproval), `MultitouchAvailability`(unknown, available, frameworkUnavailable, noTrackpad, framesNotReceived), `TrackpadDevice`, `GestureRuntimeStatus`(가용성, 기기, 실행 여부, 이벤트 탭 활성, 마지막 인식 제스처), `SystemTrackpadGesture`(12가지 시스템 제스처), `SystemGestureConflict`.

통합 단계가 찾는 구체 타입 이름(각 트랙이 이 이름으로 만든다)

| 트랙 | 타입 | 생성자 |
| --- | --- | --- |
| engine | `public struct TrackpadGestureRecognizer: GestureRecognizer` (GestureEngine) | `init(configuration:)` |
| system | `JSONSettingsStore: SettingsPersisting` | `init()`. 파일은 `~/Library/Application Support/FourGesture/settings.json` |
| system | `GestureRuntime: GestureRuntimeControlling` | `init(presenter: any GestureFeedbackPresenting, makeRecognizer: @escaping @Sendable (GestureRecognizerConfiguration) -> any GestureRecognizer)` |
| system | `AccessibilityPermissionMonitor: AccessibilityPermissionControlling` | `init()` |
| system | `LaunchAtLoginController: LaunchAtLoginControlling` | `init()` |
| ui | `GestureFeedbackOverlay: GestureFeedbackPresenting` | `init()` |
| ui | `AppModel` (`@MainActor @Observable`) | `init(services: AppServices)` |

2단계 동안 시스템 트랙은 `Sources/Tools/Gestures/Core` 안의 자체 대역 인식기(`StubGestureRecognizer`)로, UI 트랙은 `Sources/App` 안의 미리보기용 서비스 대역으로 작업했다(이름 규칙은 7.2 절). 3단계 통합에서 앱 조립을 `TrackpadGestureRecognizer` 로 바꾸고 대역 인식기를 지웠다. 파이프라인 단위 테스트는 `Tests/Gestures/Core/Support/PipelineRecordingRecognizer.swift` 를, 전체 경로 테스트(`Tests/Gestures/Integration`)는 실제 엔진을 쓴다.

## 3. 스레드 모델

| 실행 위치 | 하는 일 |
| --- | --- |
| MT 기기별 전용 스레드 | 원시 레코드를 `TouchFrame` 으로 복사 → 파이프라인 `Mutex` 안에서 timestamp clamp, `process`, 결과를 순서 채널에 yield |
| 이벤트 탭 전용 스레드 | 같은 `Mutex` 안에서 timestamp clamp, `buttonDown`/`buttonUp`/`assessScroll`, 스냅샷으로 클릭 액션 해석, 결과를 순서 채널에 yield → 그 자리에서 통과·억제·변환 결정. MainActor 를 기다리지 않고 AX 를 조회하지 않는다 |
| 시스템 타이머(직렬 큐) | `nextDeadline` 에 맞춰 `Mutex` 안에서 `advance(to: 그 순간의 systemUptime)`. 결과를 순서 채널에 yield. 판정이 아직 남아 있으면(타이머가 일찍 울림) 다시 건다 |
| MainActor | 순서 채널의 단일 소비 루프: 액션 실행, AX 창 조작, 오버레이. 그 밖에 설정 저장, 커서 아래 앱 조회(창 서버로 소유자 판정. Finder 빈 영역 AX 조회만 전용 큐)와 `configure` 요청, `cancelWindowManipulation`·`reset` 호출 |

- 파이프라인(`final class ...: Sendable`, 저장 속성은 `let` + `Mutex`/`Atomic`)은 앱 수명 동안 살아 있다. refcon 은 이 객체를 가리킨다(플랫폼 노트 a7, f).
- Mutex 가 보호하는 상태: 인식기(`any GestureRecognizer`), 마지막으로 넘긴 timestamp, 설정 스냅샷(`GestureSettings`), 마지막 `configure` 때의 커서 아래·최전면 bundle id, 순서 채널의 continuation. 인식기는 Sendable 값이라 `Mutex` 에 넣는다. GestureCore 의 모든 공개 타입은 Sendable 값 타입이다.
- 순서 채널: 인식기가 낸 `[GestureEvent]` 와 탭 스레드가 해석한 클릭 액션은 모두 잠금을 쥔 채로 `AsyncStream` continuation 하나에 yield 한다. MainActor 에서 호출한 `configure`, `reset`, `cancelWindowManipulation` 의 반환값도 같은 잠금 안에서 같은 continuation 에 yield 한다. MainActor 의 소비 루프 하나가 순서대로 처리한다. 그래서 MainActor 가 처리하는 순서는 Mutex 안에서 만들어진 순서와 같다. 경로별로 `Task { @MainActor in }` 를 따로 만들지 않는다. 빈 결과는 yield 하지 않는다(약 125 Hz 프레임마다 작업을 만들지 않기 위해서다).
- 방어 규칙(시스템): 짝 규칙(2.3)을 믿되, `.began` 없이 온 중간·종료 이벤트와 중복 종료 이벤트는 무시한다.
- 접촉 수를 `Atomic<Int>` 에 따로 둘 경우(상태 표시, `framesNotReceived` 판정 등) 2.1 절의 손가락 수 규칙을 쓴다. 클릭 판정에는 쓰지 않는다. 클릭 판정은 `buttonDown` 결과만 쓴다.
- `@unchecked Sendable`, `DispatchQueue.main.sync`, 콜백 스레드의 `MainActor.assumeIsolated` 는 쓰지 않는다.
- FourGesture 자신의 프로세스로 가는 AX 요청을 만들지 않는다. 시스템 전체 요소로 히트 테스트하지 않고, 창 서버로 소유자를 정한 뒤 다른 프로세스의 앱 요소에만 묻는다. 자기 프로세스로 가는 요청은 호출 스레드에서 AppKit·SwiftUI 를 실행해 메인 밖에서는 앱이 죽는다(`docs/bug/settings-window-crash-2026-12-13.md`).

## 4. 이벤트 흐름

1. 프레임: MT 콜백 → `TouchFrame` → (Mutex) clamp, `process` → `[GestureEvent]` → 순서 채널 → MainActor.
2. 이산 이벤트: `settings.resolvedAction(for:cursorBundleIdentifier:frontmostBundleIdentifier:)` 로 액션을 구한다. `nil`·`.none` 이면 무시한다. 트랙패드 제스처의 키 합성 액션은 사양 7.2 대로 커서 아래 창을 먼저 활성화한다. 활성화하지 못하면(커서 아래에 창이 없거나 앞으로 가져오지 못했고, 그 요소의 앱이 최전면도 아니면) 그 액션의 나머지 단계를 실행하지 않는다. 바인딩은 커서 아래 앱으로 해석했는데 키가 최전면 앱에 가는 것을 막기 위해서다. 화면이 잠겨 있으면 어떤 액션도 실행하지 않는다. `holdsPhysicalPress` 제스처는 액션 뒤 왼쪽 버튼 업을 합성한다.
3. 창 이동·크기 조절: `.began` 에서 커서 아래 창과 커서 위치를 기록하고 표시기를 띄운다. 이후 커서 이동에 따라 AX 로 창을 옮기거나 키운다. 대상 창이 없거나 크기 설정이 실패하면 `cancelWindowManipulation` 을 부른다. `.modeChanged` 는 표시기만 바꾼다. `.ended` 에서 정리한다. 모드 중 물리 클릭은 엔진이 `.suppress` + `.ended` 로 돌려준다. 진행 중이 아닐 때 온 `.modeChanged`·`.ended` 는 무시한다.
4. 자동 스크롤: `.began` 에서 방향 억제 상태를 시작하고, `.changed` 마다 픽셀 스크롤 이벤트를 post 한다. `.ended` 에서 끝낸다.
5. 문자 그리기: 모든 `.characterDrawing` 이벤트를 `GestureFeedbackPresenting.present` 로 넘긴다. 한 손가락 방식은 `.began` 을 받으면 바로 커서 위치를 저장하고, `present(.began)` 을 부른 뒤 커서를 숨긴다. `.ended`/`.cancelled` 에서 커서를 저장한 위치로 되돌린다. `.began` 이 MT 스레드에서 MainActor 까지 오는 몇 ms 동안 손가락이 커서를 조금 움직일 수 있다. 실기에서 어긋남이 보이면 시스템 트랙은 MT 콜백(잠금 안)에서 커서 위치를 읽어 이벤트와 함께 채널로 보내는 방식으로 바꿔도 된다. `.discrete(.character)` 는 2번과 같다(최전면 앱 기준, 창 활성화 없음).
6. 클릭·스크롤: 2.4 절.
7. 시간: 매 호출 뒤 잠금 안에서 `nextDeadline` 을 읽어 타이머를 다시 건다.
8. 설정과 맥락: UI 의 `AppModel` 이 `GestureSettings` 를 바꾸면 `SettingsPersisting.save` 와 `GestureRuntimeControlling.apply` 를 부른다. 런타임은 설정 스냅샷을 Mutex 에 넣고, 커서 아래 앱이나 최전면 앱이 바뀔 때 구성을 다시 만들어 `configure` 한다. 커서 아래 앱은 모든 기기의 손가락 수 합이 0 에서 1 이상이 될 때(`touchBegan`)와 다시 0 이 될 때(`touchEnded`) 조회한다. 조회는 비동기라 터치 첫 프레임에는 직전 조회 결과가 쓰인다. 뗄 때도 조회하는 것은 포인팅으로 커서를 다른 앱 위로 옮긴 뒤 이어지는 터치가 첫 프레임부터 그 앱의 구성을 쓰게 하려는 것이다(3단계 통합에서 추가, Side Scroll 처럼 첫 프레임에 진입을 판정하는 제스처 때문). 2.7 절의 구성 변경 규칙 때문에 이 재구성은 진행 중인 모드를 끝내지 않는다.
9. 수명: 잠자기·기기 재생성·세션 비활성·트랙패드 끔에서 `reset()` 이 돌려준 종료 이벤트를 순서 채널로 보내 3~5번처럼 처리한다.

## 5. 사양 대조표

### 5.1 제스처

| 사양 제스처 | 계약 요소 | 종류 |
| --- | --- | --- |
| One-Fix Left-Tap / Right-Tap | `TrackpadGesture.oneFixLeftTap` / `.oneFixRightTap` | `.discrete`. 탭 클릭 억제는 `buttonDown` 의 `.suppress` |
| One-Fix One-Slide | `.oneFixOneSlide`, `requiredAction = .moveResize` | `.windowManipulation` 이벤트. 진입만 `availableGestures` 로 막는다 |
| One-Fix Two-Slide-Up / Down | `.oneFixTwoSlideUp` / `.oneFixTwoSlideDown` | `.discrete` |
| One-Fix-Press Two-Slide-Up / Down | `.oneFixPressTwoSlideUp` / `.oneFixPressTwoSlideDown`, `holdsPhysicalPress` | `.discrete`. 눌림은 `buttonDown`/`buttonUp` 으로 안다 |
| Two-Fix Index / Middle / Ring-Double-Tap | `.twoFixIndexDoubleTap` / `.twoFixMiddleDoubleTap` / `.twoFixRingDoubleTap` | `.discrete` |
| Two-Fix One-Slide-Up / Down / Left / Right | `.twoFixOneSlideUp` / `Down` / `Left` / `Right` | `.discrete`, 같은 터치에서 반복 |
| Three-Finger Tap | `.threeFingerTap` | `.discrete` |
| Three-Finger Click | `.threeFingerClick` | `ClickAssessment.clickGesture` |
| Three-Finger Pinch-In / Out | `.threeFingerPinchIn` / `.threeFingerPinchOut` | `.discrete`, 반대 방향 반복 |
| Three-Swipe-Up / Down / Left / Right | `.threeSwipeUp` / `Down` / `Left` / `Right` | `.discrete`. 스와이프 중 스크롤은 `assessScroll` |
| Four-Finger Tap | `.fourFingerTap` | `.discrete`. T/2 확인은 `nextDeadline` + `advance(to:)` |
| Four-Finger Click | `.fourFingerClick` | `ClickAssessment.clickGesture` |
| Four-Swipe-Up / Down / Left / Right | `.fourSwipeUp` / `Down` / `Left` / `Right` | `.discrete` |
| Pinky-To-Index / Index-To-Pinky | `.pinkyToIndex` / `.indexToPinky` | `.discrete` |
| Left-Side / Right-Side Scroll | `.leftSideScroll` / `.rightSideScroll`, `requiredAction = .autoScroll`, `SideScrollEdge` | `.autoScroll` 이벤트. 진입만 `availableGestures` 로 막는다 |
| All Unassigned Gestures | `ApplicationGestureBindings.unassignedGestures` (`UnassignedGesturesEntry`) | 설정 |
| 문자 제스처 39개 | `CharacterGesture` 각 case, `GestureID.character` | `.characterDrawing` + `.discrete` |
| 두 손가락 그리기 | `CharacterDrawingMethod.twoFinger` | `.characterDrawing(.began)` 은 검증(구간 5개) 뒤 |
| 한 손가락 그리기 | `CharacterDrawingMethod.oneFinger` | `.characterDrawing(.began(.oneFinger, path: []))` 은 시작 즉시. 커서 저장·숨김·복귀는 시스템 |
| 그림 창과 힌트 | `CharacterDrawingEvent` + `GestureFeedbackPresenting.present` | 화면은 `.began` 시점의 커서 화면 |
| Move / Resize 표시 아이콘 | `GestureFeedbackPresenting.showWindowManipulation` 등 | |

### 5.2 액션

| 사양 액션 | 계약 요소 |
| --- | --- |
| Previous Tab, Next Tab | `BuiltInAction.previousTab`, `.nextTab` |
| Open Link in New Tab | `.openLinkInNewTab` (`clickConversion = .commandLeft`) |
| Close / Close Tab | `.closeTab` |
| Open Recently Closed Tab | `.reopenClosedTab` |
| Select Tab Above Cursor (Safari only) | `.selectTabAboveCursor`. Safari 한정은 시스템 실행 규칙 |
| Refresh, Quit, Hide | `.refresh`, `.quit`, `.hide`. Quit 의 Finder 예외(사양 7.2 의 AppleScript)는 AX 로 바꾼다: Finder 의 `AXWindows` 마다 닫기 버튼에 `kAXPressAction`. Apple Events 를 쓰지 않는다 |
| Full Screen, Minimize, Zoom | `.fullScreen`, `.minimize`, `.zoom` |
| Maximize, Maximize Left, Maximize Right, Un-Maximize | `.maximize`, `.maximizeLeft`, `.maximizeRight`, `.unmaximize`. 창별 원래 크기 기억은 시스템(`Sources/Tools/Gestures/Core/Windows`) |
| Show Desktop, Mission Control, Application Windows, Application Switcher | `.showDesktop`, `.missionControl`, `.applicationWindows`, `.applicationSwitcher` |
| Launchpad | `.launchpad`. macOS 26 이후 UI 이름은 "앱(Apps)", 실행은 `com.apple.launchpad.toggle` |
| Dashboard | 표현하지 않는다. macOS 10.15 에서 제거되어 실행할 대상이 없다 |
| Scroll to Top, Scroll to Bottom | `.scrollToTop`, `.scrollToBottom` + `ActionOptions.scrollToEdgeMethod` |
| Left Click, Middle Click, Right Click | `.leftClick`, `.middleClick`, `.rightClick` (`clickConversion`) |
| Play / Pause, Next, Previous | `.playPause`, `.nextTrack`, `.previousTrack` |
| Volume Up, Volume Down | `.volumeUp`, `.volumeDown` |
| Brightness Up, Brightness Down | `.brightnessUp`, `.brightnessDown` |
| Launch Browser, Launch Finder | `.launchBrowser`, `.launchFinder` |
| Open File... | `GestureAction.openFile(path:)`. `.scpt`·`.scptd` 는 `osascript` 로 실행하되 다른 앱을 제어하는 스크립트는 지원하지 않는다(2.5 절). 실패 안내는 `presentActionFailure` |
| Open Website... | `GestureAction.openURL(_:)` |
| Move / Resize | `.moveResize` (`isModeAction`) |
| Auto Scroll | `.autoScroll` (`isModeAction`) |
| - (no action) | `GestureAction.none` |
| New, Open, Save, New Tab, Copy, Paste | `.new`, `.open`, `.save`, `.newTab`, `.copy`, `.paste` |
| 사용자 키보드 단축키 | `GestureAction.keyboardShortcut(KeyboardShortcut)` |
| 앱 실행 (FourGesture 추가) | `GestureAction.launchApplication(ApplicationIdentity)` |

### 5.3 설정

| 사양 설정 | 계약 요소 |
| --- | --- |
| enAll, 메뉴 Turn Off / On | `GestureSettings.isEnabled` |
| enTPAll | `GestureSettings.isTrackpadEnabled` |
| ClickSpeed | `RecognitionParameters.tapDuration`, `tapDurationRange` |
| Sensitivity | `RecognitionParameters.sensitivity`, `sensitivityRange` |
| Handed | `RecognitionParameters.handedness` (`Handedness`) |
| ShowIcon | `AppPreferences.showsMenuBarIcon` |
| LogLevel | `AppPreferences.logLevel` (`LogLevel`: quiet, standard, info, debug) |
| enCharRegTP | `CharacterRecognitionSettings.isEnabled` |
| enOneDrawing | `CharacterRecognitionSettings.isOneFingerDrawingEnabled` |
| enTwoDrawing | `CharacterRecognitionSettings.isTwoFingerDrawingEnabled` |
| 획 표시 (포크 옵션) | `CharacterRecognitionSettings.showsStrokes` |
| charRegIndexRingDistance, Reset | `RecognitionParameters.indexRingDistance`, `defaultIndexRingDistance` |
| Auto Set 보정 | UI 가 인식을 끈 사본을 `apply` 한 뒤 `GestureRuntimeControlling.touchFrames()` 의 두 손가락 x 간격으로 계산해 `indexRingDistance` 에 쓰고, 저장된 설정을 다시 `apply` 한다(2.8 절) |
| 앱별 명령 목록, All Applications, 제스처별·앱별 체크박스, Other... | `GestureBindingTable`, `ApplicationGestureBindings`, `GestureBinding.isEnabled`, `ApplicationIdentity` |
| Restore Defaults (탭별) | 인식 탭만 `RecognitionParameters.defaults`. 제스처·문자 탭은 기본 바인딩이 없으므로 "모두 지우기"(빈 표)로 바꿨다(2.6 절) |
| 바인딩 프리셋 내보내기·가져오기 (FourGesture 추가) | `GestureBindingPreset`, `GestureSettings.bindingPreset` (2.6 절) |
| 로그인 시 실행 | `LaunchAtLoginControlling` + `AppPreferences.launchAtLogin` 미러 |
| 리비전 마이그레이션 | `GestureSettings.schemaVersion`, `currentSchemaVersion`. 다운그레이드·손으로 고친 파일은 관대한 디코드(2.6 절) |
| Scroll to Top 키 선택 (플랫폼 노트 d5) | `ActionOptions.scrollToEdgeMethod` |
| 시스템 제스처 충돌 안내 (사양 3.4, 플랫폼 노트 e2) | `GestureRuntimeControlling.systemGestureConflicts`, `SystemGestureConflict` |
| 권한 안내 | `AccessibilityPermissionControlling`, 이벤트 탭 상태 `GestureRuntimeStatus.isEventTapActive`, 프레임 차단 `MultitouchAvailability.framesNotReceived` |

사양 9절의 Magic Mouse 항목(제스처, `enMMAll`, `MMHanded`, Quick Tab Switching, 마우스 문자 제스처)은 범위 밖이라 표현하지 않는다.

## 6. `Sources/Tools/Gestures/Core` 디렉터리 책임 (시스템 트랙)

| 디렉터리 | 책임 |
| --- | --- |
| `Contracts` | 앱 서비스 계약(2단계 동안 동결) |
| `Multitouch` | `dlopen`/`dlsym` 브리지, 필수 심볼 검사, 기기 열거와 분류, 콜백 등록·해제, 원시 레코드 → `TouchFrame` 변환(거르지 않음, 시계 변환), IOKit 핫플러그, 파이프라인(Mutex 안의 인식기·timestamp clamp·설정 스냅샷·순서 채널), 스냅샷 기반 클릭 액션 해석(`TouchPipeline.buttonDown` → `ClickDecision`. 해석과 채널 yield 가 같은 잠금 안에서 일어나야 해서 여기에 둔다), 터치 시작·끝 알림, `framesNotReceived` 판정 |
| `Events` | 이벤트 탭 전용 스레드, `ClickDecision` 적용과 down·dragged·up 짝 맞추기, 클릭 변환, 스크롤 억제, 탭 재활성화, 키·마우스·스크롤·미디어 키 합성 |
| `Actions` | `GestureAction` 실행기, 앱별 키 예외(사양 7.2), Finder Quit 의 AX 창 닫기, 자판 배열 대응, 파일·URL·앱·스크립트 열기, Dock 알림(`CoreDockSendNotification`)과 대체 경로 |
| `Windows` | 커서 아래 요소와 앱 조회, 창 활성화, AX 창 이동·크기·전체 화면·최소화·확대, Maximize 계열 원래 크기 기억, Move / Resize 진행 |
| `Settings` | `JSONSettingsStore`(읽지 못한 파일 백업), 로그 수준 적용 |
| `System` | `GestureRuntime` 조립, 부작용 경계(`SystemEffects`: 이벤트 탭, 액션, 창 조작, 자동 스크롤, 그리기 커서, 커서 아래 앱 조회), 권한 감시와 이벤트 탭 생성·제거, `AccessibilityPermissionMonitor`, `SMAppService` 로그인 항목, 잠자기·깨우기·세션 수명, 트랙패드 시스템 설정 읽기와 충돌 계산 |

## 7. 2단계 트랙별 소유 범위 (2단계 한정)

이 절의 소유 범위와 7.2 절, 8절은 2단계 병렬 구현 동안의 규칙이고 3단계부터는 적용하지 않는다. 기록으로 남긴다. 7.1 절의 검증 명령은 CI 와 단계 사이 검증에 계속 쓴다.

| 트랙 | 쓸 수 있는 경로 |
| --- | --- |
| engine | `Packages/GestureKit/Sources/GestureEngine/**`, `Packages/GestureKit/Tests/GestureEngineTests/**`(`Fixtures/` 포함), `docs/memory/engine-*.md` |
| system | `Sources/Tools/Gestures/Core/**` (`Sources/Tools/Gestures/Core/Contracts/**` 제외), `Tests/Gestures/Core/**`, `Sources/Resources/Core.xcstrings`, `docs/memory/system-*.md` |
| ui | `Sources/App/**`, `Sources/Tools/Gestures/Features/**`, `Sources/Resources/**` (`Core.xcstrings` 와 `Assets.xcassets/AppIcon.appiconset/**` 제외), `Tests/App/**`, `Tests/Gestures/Features/**`, `docs/memory/ui-*.md` |
| release | `.github/**`, `Scripts/**`, `Resources/**`(README 용 아이콘), `README.md`, `docs/RELEASE.md`, `docs/VERSIONING.md`, `Sources/Resources/Assets.xcassets/AppIcon.appiconset/**` |
| 메인 | `docs/PROCESS.md`, `docs/acknowledge/**`, 이 문서, 계약 파일, Git |

- 문자열 현지화: UI 는 `Localizable.xcstrings`, 시스템은 `String(localized:table: "Core")` 와 `Core.xcstrings` 를 쓴다. 한 카탈로그를 두 트랙이 함께 고치지 않기 위해서다.
- 테스트 부채·버그 기록은 `docs/quality-assurance/<트랙>-*.md`, `docs/bug/<트랙>-*.md` 처럼 트랙 접두사를 붙인 새 파일로 쓴다.
- `project.yml` 이 `Sources/**`, `Tests/**` 를 통째로 포함하므로 새 파일을 추가해도 프로젝트 파일을 고칠 필요가 없다.
- CI 는 7.1 의 검증 명령 네 개와 `Scripts/check-version.sh` 를 실행한다.

### 7.1 검증 명령 (CI, 단계 사이 메인 검증)

```sh
swift test --package-path Packages/GestureKit
xcodegen generate --spec project.yml
xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug -derivedDataPath build -destination 'platform=macOS' test
```

### 7.2 2단계 병렬 작업 규칙 (2단계 한정)

시스템 트랙과 UI 트랙은 같은 앱 타깃·모듈에 동시에 쓴다. 같은 `-derivedDataPath build` 로 동시에 빌드하면 Xcode 빌드 DB 잠금 오류가 나고, 서로의 작성 중 파일 때문에 자기 잘못이 아닌 실패를 볼 수 있다.

실행 계획(메인 결정, 개정 2): 2단계에서 앱 타깃은 시스템 → UI 순서로 한 번에 한 에이전트만 고친다. 엔진 트랙(패키지)과 release 트랙(앱을 빌드하지 않음)만 그와 동시에 진행한다. 그래서 앱 타깃을 동시에 빌드하는 트랙은 없지만, 아래 스크래치 경로와 이름 규칙은 그대로 따른다.

- 2단계 동안 각 트랙은 7.1 대신 아래처럼 자기 스크래치 경로를 쓴다. `<scratch>` 는 각 에이전트의 스크래치 디렉터리다.

  ```sh
  swift test --package-path Packages/GestureKit --scratch-path <scratch>/spm-<트랙>
  xcodegen generate --spec project.yml
  xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug -derivedDataPath <scratch>/dd-<트랙> CODE_SIGNING_ALLOWED=NO build
  xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug -derivedDataPath <scratch>/dd-<트랙> -destination 'platform=macOS' test
  ```

  `xcodegen generate --project <다른 경로>` 로 프로젝트를 저장소 밖에 만드는 방법은 쓰지 않는다. 생성된 프로젝트의 `INFOPLIST_FILE`, 소스 경로, 로컬 패키지 경로가 생성 위치 기준 상대 경로라 빌드가 깨진다(2026-12-12 확인). `xcodegen generate` 는 1초 안에 끝나고 같은 입력이면 같은 결과를 쓰므로 저장소 안에서 실행한다.
- 파일은 항상 컴파일되는 상태로 저장한다. 아직 없는 심볼을 참조하는 파일을 남겨 두지 않는다.
- 상대 트랙 파일 때문에 빌드가 실패하면 한 번 다시 실행해 보고, 그래도 실패하면 고치지 말고 파일과 오류를 보고한다.
- 같은 모듈 안 이름 충돌을 막는 규칙
  - UI 트랙의 미리보기용 서비스 대역은 `Sources/App/Preview/` 에 두고 `Preview` 접두사를 쓴다(예: `PreviewGestureRuntime`).
  - 시스템 트랙의 대역 인식기와 대역 표시기는 `Stub` 접두사를 쓴다(예: `StubGestureRecognizer`, `StubFeedbackPresenter`).
  - `Constants`, `Log`, `Helpers` 같은 범용 이름의 최상위 타입은 만들지 않는다. 상수는 쓰는 타입 안에 둔다.
  - `Logger`, `Bundle`, `NSScreen` 등 공용 타입의 확장에 넣는 static 멤버와 그 파일 이름은 트랙 접두사로 시작한다(시스템 `core`, UI `ui`. 예: `Logger.coreEventTap`, `Logger.uiSettings`, `Logger+Core.swift`).

## 8. 계약 파일과 동결 규칙 (2단계 한정)

3단계 통합은 메인이 승인한 범위에서 계약 문구(GestureCore 문서 주석, 이 문서)와 `project.yml` 을 고쳤다(9.1 절 개정 3). 아래 규칙 3(저장 형식 불변)은 단계와 무관하게 계속 지킨다.

동결 파일(2단계 동안 어느 트랙도 수정하지 않는다)

- `Packages/GestureKit/Package.swift`
- `Packages/GestureKit/Sources/GestureCore/**`
  - `Touch/TouchPoint.swift`, `Touch/TouchContact.swift`, `Touch/TouchFrame.swift`
  - `Catalog/TrackpadGesture.swift`, `Catalog/CharacterGesture.swift`, `Catalog/GestureID.swift`
  - `Events/GestureEvent.swift`, `Events/PhysicalInput.swift`
  - `Actions/BuiltInAction.swift`, `Actions/GestureAction.swift`
  - `Settings/RecognitionParameters.swift`, `Settings/CharacterRecognitionSettings.swift`, `Settings/AppPreferences.swift`, `Settings/GestureBindingTable.swift`, `Settings/DefaultBindings.swift`, `Settings/GestureSettings.swift`, `Settings/LenientDecoding.swift`
  - `Recognition/GestureRecognizer.swift`, `Recognition/GestureRecognizerConfiguration.swift`
- `Packages/GestureKit/Tests/GestureCoreTests/**`
- `Sources/Tools/Gestures/Core/Contracts/AppServiceContracts.swift`, `Sources/Tools/Gestures/Core/Contracts/AppServiceTypes.swift`
- `project.yml`, `Sources/Info.plist`, `.gitignore`

`Packages/GestureKit/Tests/GestureEngineTests/Fixtures/**` 와 `TouchFrameFixtureTests.swift` 는 엔진 트랙 소유다. 견본 `one-finger-tap.json` 을 지우면 `TouchFrameFixtureTests` 도 함께 고친다. 동결된 `Package.swift` 의 `resources` 선언이 이 폴더를 가리키므로 폴더를 지우거나 비우지 않는다.

규칙

1. 계약 파일을 고쳐야 하면 고치지 말고 메인에 보고한다. 보고에는 필요한 이유, 바꿀 선언, 다른 트랙에 미치는 영향을 적는다. 메인이 단계 사이에 반영하고 모든 트랙에 알린다.
2. 자기 모듈 안에서 계약 타입에 `extension` 으로 도우미를 더하는 것은 허용한다(예: GestureEngine 의 벡터 연산, `Sources/Tools/Gestures/Core` 의 `LaunchAtLoginState(status:)`). 의미를 바꾸는 재정의나 새 프로토콜 준수 추가로 다른 트랙의 동작을 바꾸지 않는다.
3. 저장 형식(`raw value`, case 이름, 레이블, 키 이름)은 1단계 이후에도 바꾸지 않는다. 바꿔야 하면 `schemaVersion` 을 올리고 마이그레이션을 함께 만든다.
4. 모르는 동작은 추측으로 계약에 넣지 않는다. 실기 확인이 필요한 수치와 원시 필드 의미는 엔진·시스템 구현 안에 두고 문서에 근거 수준을 적는다.

## 9. 결정과 근거

- Dashboard 액션은 제외했다. macOS 10.15 이후 대상이 없다.
- Launchpad 는 case 이름을 사양대로 두고 UI 에서 "앱(Apps)" 으로 보인다(플랫폼 노트 d1).
- 우선 규칙은 하나로 통일했다. 사양 8.3 은 클릭류와 모드 진입에 "앱 항목에 있으면(꺼져 있어도) 전역을 보지 않는" 더 단순한 조회를 쓰지만, FourGesture 는 모든 제스처에 4단계 규칙을 적용한다. 사용자가 보기에 같은 체크박스가 제스처마다 다르게 동작하지 않게 하려는 것이다.
- 앱은 프로세스 이름이 아니라 bundle id 로 식별한다. Jitouch 의 Chrome, Word 별칭 처리가 필요 없다.
- 문자 제스처 액션 목록 제한(사양 7.1)은 `isOfferedForCharacterGestures` 로 UI 에만 적용하고 저장·실행은 막지 않는다. Brightness, New·Open·Save·Copy·Paste·New Tab 은 트랙패드 메뉴에도 보여도 된다(사양 7.1 의 엔진 전용 액션).
- 기본 바인딩은 두지 않는다(2026-12-13 사용자 결정, `docs/acknowledge/2026-12-12-project-defaults.md`). 사용자가 처음부터 지정하고, 다른 Mac 의 구성은 프리셋으로 옮긴다. v0.1.0 은 사양 2.82.1 코드 기본값(트랙패드 9개, 문자 12개)을 넣었고, 테스트는 그 표를 `Tests/Gestures/Core/Support/JitouchDefaultBindings.swift` 의 `jitouchDefaults` 로 명시해 전체 경로(`JitouchDefaultBindingPathTests` 등)를 계속 확인한다. 충돌 안내는 사용자가 지정한 바인딩에만 뜬다. 예를 들어 Three-Finger Tap 을 지정하면 시스템 기본값 "3손가락 탭으로 찾아보기" 와 겹친다고 안내하고, 3손가락 드래그(손쉬운 사용 설정, 기본 꺼짐)를 켠 사용자에게는 One-Fix Two-Slide-Down·One-Fix-Press Two-Slide-Down 도 겹친다고 안내한다. 시스템 드래그의 마우스 다운을 엔진이 물리 클릭과 구별하지 못해 Two-Slide-Down 이 Press 변형으로 바뀔 수 있기 때문이다(`engine-review.md` 10절 6번).
- 시스템의 엄지와 세 손가락 오므리기(앱, `SystemTrackpadGesture.fourFingerPinch`)는 Three-Swipe-Down·Four-Swipe-Down 과, 펼치기(데스크탑 보기, `.fiveFingerPinch`)는 Three-Swipe-Up·Four-Swipe-Up 과 겹친다고 안내한다. 엄지가 아래 엄지로 걸러지면 세 손가락 스와이프로, 걸러지지 않으면 네 손가락 스와이프로 인식된다(합성 입력으로 확인, `SystemGestureFalsePositiveTests.testThumbAndThreeFingerPinchEmitsOnlyVerticalSwipes`). case 이름은 시스템 설정 키(`TrackpadFourFingerPinchGesture`, `TrackpadFiveFingerPinchGesture`)를 따른다.
- 테스트는 vslight 관례대로 XCTest 를 쓴다.
- 타임스탬프는 모두 `systemUptime` 시계이고, 단조성은 파이프라인의 clamp 로 보장한다. 인식기가 오래된 입력을 버리면 클릭이 상태 변경 없이 `.pass` 되어 모드 종료, 그리기 취소, One-Fix 탭 억제, 세 손가락 클릭 뒤 탭 억제가 조용히 깨지기 때문이다.
- Apple Events 는 쓰지 않는다(플랫폼 노트 g). entitlement 파일과 `NSAppleEventsUsageDescription` 을 두지 않아 서명은 vslight `release.yml` 과 같다. 대가로 다른 앱을 제어하는 `.scpt` 는 지원하지 않는다. Finder Quit 은 AX 로 창을 닫는다. 이 동작들은 실기에서 확인해야 한다. 사용자가 스크립트 지원을 원하면 entitlement(`com.apple.security.automation.apple-events`), `NSAppleEventsUsageDescription`, `project.yml` 의 `CODE_SIGN_ENTITLEMENTS`, release 서명의 `--entitlements` 를 함께 추가한다.
- 설정 디코드는 관대하게 한다. 이후 버전이 제스처나 액션을 추가해도, 다운그레이드하거나 손으로 고친 파일에서 설정 전체를 잃지 않게 하려는 것이다. 대가로 모르는 항목은 다음 저장 때 사라진다.

### 9.1 개정 이력

| 개정 | 날짜 | 내용 |
| --- | --- | --- |
| 6 | 2026-12-13 | 설정 창 충돌 수정: 커서 아래 앱·창은 창 서버로 소유자를 먼저 정하고 자기 프로세스에는 AX 를 묻지 않는다(3절 규칙 추가). 계약 변경 없음(`CursorApplicationLocating` 그대로) |
| 5 | 2026-12-13 | 사용자 결정: 기본 바인딩 제거(`DefaultBindings.swift` 삭제, 새 설정의 바인딩 표는 빈 표), 바인딩 프리셋 `GestureBindingPreset`(형식 표시·버전, 관대한 디코드와 버린 항목 수, `GestureSettings.bindingPreset`), `GestureBindingTable.allBindings` 추가. 탭별 기본값 복원은 인식 탭만 남기고 제스처·문자 탭은 "모두 지우기". 리뷰 수정: 바인딩 표 디코드가 같은 bundle id 의 앱 항목을 첫 항목만 남긴다 |
| 4 | 2026-12-12 | 3단계 리뷰 수정(`docs/bug/review-2026-12-12.md`): 커서 아래 창 활성화 실패 시 액션 생략, 화면 잠금 중 액션 생략, 이벤트 탭 설치 조건(권한 + 인식 켜짐 + 트랙패드)과 MainActor 밖 권한 감시, 3손가락 드래그 겹침 확대, 쓰이지 않던 `InertGestureRecognizer`·`GestureRecognizerConfiguration.disabled` 삭제 |
| 3 | 2026-12-12 | 3단계 통합: 앱이 GestureEngine 을 링크하고 `TrackpadGestureRecognizer` 를 쓴다(대역 인식기 삭제). 계약 문구 정정 6건(`assessScroll` 은 기한 정산·최신 timestamp 와 무관, `ClickAssessment.events` 는 disposition 과 무관하게 순서 채널로, 사용 불가 문자는 `.ended(x)` 만, 한 손가락 그리기 `.began` 뒤 같은 호출의 `.extended`, One-Fix 탭 클릭 억제는 왼쪽 버튼만, 모든 기기의 빈 프레임 전달과 기기 목록 재생성 때 `reset()`). 동작 변경 3건(대기 중 손가락 0개면 창 이동 대기 모드 버림, 세 손가락 스크롤 억제는 연속 스크롤만, 엄지와 세 손가락 오므리기·펼치기 충돌 안내). 커서 아래 앱을 터치 끝에도 조회. 1절 의존 방향, 6절 표 정정. 7·8절은 2단계 한정 |
| 2 | 2026-12-12 | 메인 결정 반영: release 트랙 소유 범위에 `Resources/**` 추가, 2단계 앱 타깃 작업을 시스템 → UI 순서로 직렬화 |
| 1 | 2026-12-12 | 계약 검토 반영: 타임스탬프 clamp 와 `advance` no-op 규칙, 클릭·스크롤 시각 출처, 연속 이벤트 짝 규칙, 순서 채널, `availableGestures` 는 진입만 막음, 한 손가락 그리기 즉시 `.began`, Apple Events 미사용과 Finder Quit AX 처리, `MultitouchAvailability.framesNotReceived`, 손가락 수 규칙, `touchFrames` 는 인식 여부와 무관, 관대한 설정 디코드와 백업 의무, 탭 스레드 스냅샷 규칙, 엔진 테스트 fixture 리소스, 권한 감시 주체, 2단계 병렬 빌드 규칙 |
