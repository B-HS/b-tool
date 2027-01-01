# UI 설계 (2단계 UI 트랙)

작성일 2026-12-12. 앱 모델, 메뉴 막대, 설정 화면, 오버레이, 문자열의 구조와 시스템 서비스 연결을 적는다. 3단계 리뷰 수정(`docs/bug/review-2026-12-12.md`)의 시작 창, 중복 실행, 설정 창 수명, 문자열 변경과, 2026-12-13 의 기본 바인딩 제거·프리셋 내보내기·가져오기를 반영했다. 계약은 `docs/memory/architecture.md`(이하 아키텍처)를, 시스템 쪽 내부는 `docs/memory/system-design.md` 를 따른다.

## 1. 구성 요소

| 위치 | 타입 | 역할 |
| --- | --- | --- |
| `Sources/App/FourGestureApp.swift` | `FourGestureApp` | `@main`. `MenuBarExtra(isInserted:)` 하나만 둔다. 아이콘 표시는 `settings.preferences.showsMenuBarIcon` 과 양방향으로 묶인다 |
| `Sources/App/AppDelegate.swift` | `AppDelegate` | 조립 지점. `JSONSettingsStore`, `GestureRuntime`(실제 인식기 `TrackpadGestureRecognizer`, 3단계 통합에서 대역 인식기를 바꿈), `AccessibilityPermissionMonitor`, `LaunchAtLoginController`, `GestureFeedbackOverlay` 를 만들고 `AppModel` 에 넘긴다. 시작 때 중복 실행 확인 → `launch(in:)` → 필요하면 설정 창(2.1), 종료 때 `shutdown()`, 다시 실행(reopen) 때 설정 창 |
| `Sources/App/AppModel.swift` | `AppModel` | `@MainActor @Observable`. 설정 값의 단일 소유자. 서비스는 계약 프로토콜로만 든다 |
| `Sources/App/AppLaunchContext.swift` | `AppLaunchContext` | XCTest 호스트 판별(`XCTestConfigurationFilePath`, `XCTestBundlePath`, `XCTestSessionIdentifier` 환경 변수) |
| `Sources/App/SettingsWindowController.swift` | `SettingsWindowController` | `NSTabViewController`(`.toolbar`) + 탭마다 `NSHostingController`. 창 스타일 `.preference`. `show()` 때 창을 만들고, 닫힐 때(`windowWillClose`) 고른 탭만 기억하고 창을 놓는다 |
| `Sources/App/MenuBarMenu.swift` | `MenuBarMenu` | 메뉴 막대 메뉴(`.menu` 스타일) |
| `Sources/App/Preview/*` | `PreviewAppServices`, `PreviewSettingsStore`, `PreviewGestureRuntime`, `PreviewAccessibilityPermission`, `PreviewLaunchAtLogin` | 미리보기·테스트·화면 캡처용 서비스 대역. 호출을 기록한다. `PreviewAppServices.sample` 은 명시적인 견본 바인딩(트랙패드 6개, 문자 4개), 앱 항목, 충돌, 권한 없음, 승인 대기 상태를 담은 견본. 인자 없는 `PreviewAppServices()` 는 바인딩이 없는 새 설치 상태 |
| `Sources/Tools/Gestures/Features/Settings/**` | 탭 뷰 5개와 `SettingsTab` | 일반, 제스처, 문자, 인식, 정보 |
| `Sources/Tools/Gestures/Features/Bindings/**` | `BindingTableEditor`, `ApplicationScopeList`, `BindingList`, `TriStateCheckbox`, `GestureBindingTable` 편집 확장 | 바인딩 표 편집 화면(트랙패드·문자 공용, `BindingEditorGesture` 제네릭) |
| `Sources/Tools/Gestures/Features/Presets/**` | `BindingPresetButtons`, `BindingPresetFile`, `BindingPresetExportFile`, `BindingPresetImport`, `BindingPresetFailure` | 프리셋 가져오기·내보내기 버튼과 패널·대화상자(뷰), 파일 읽기와 크기 상한, 내보낼 데이터, 확인 문구와 개수, 실패 문구(뷰 밖 로직) |
| `Sources/Tools/Gestures/Features/Actions/**` | `ActionPicker`, `ActionPickerOptions`, `ShortcutRecorderSheet`, `WebsiteEntrySheet`, 이름·단축키 표시 확장 | 액션 선택기와 사용자 액션 입력 |
| `Sources/Tools/Gestures/Features/Catalog/**` | `BindingEditorGesture`, 제스처 이름·설명 확장 | 제스처 표시 정보 |
| `Sources/Tools/Gestures/Features/Status/**` | `GestureActivityStatus`, `TouchActivity`, 상태 문구 확장 | 메뉴와 일반 탭의 상태 표시 |
| `Sources/Tools/Gestures/Features/Feedback/**` | `GestureFeedbackOverlay`, 오버레이 뷰 3개, `ActionFailureNoticeThrottle` | `GestureFeedbackPresenting` 구현 |
| `Sources/Resources/Localizable.xcstrings` | | UI 문자열(한국어 원문, en, ja) |

의존 방향: 뷰는 `AppModel` 과 계약 프로토콜(`model.runtime`, `model.permission`, `model.launchAtLogin`)만 쓴다. `Sources/Tools/Gestures/Core` 의 구체 타입을 만드는 곳은 `AppDelegate` 하나다. vslight 와 같이 `Sources/Tools/Gestures/Features` 의 뷰가 `Sources/App` 의 `AppModel` 을 환경 값으로 받는다(같은 모듈이고 과제 요구가 "뷰는 AppModel 만 안다" 이므로).

## 2. 모델과 서비스 연결

### 2.1 수명

| 시점 | 처리 |
| --- | --- |
| `AppDelegate.init` | 서비스와 `AppModel` 생성. 조립만으로는 파일 읽기, 권한 조회, 기기 시작을 하지 않는다 |
| `applicationDidFinishLaunching` | 일반 실행이면 먼저 같은 bundle id 의 다른 프로세스를 찾는다. 있으면 그 사본의 번들을 `NSWorkspace.openApplication(at:configuration:)` 로 다시 열고(실행 중인 앱은 활성화되고 reopen 으로 설정 창을 연다) 자신은 `launch` 없이 종료한다. 없으면 `model.launch(in: .current)` 뒤 `needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem:)` 가 참이면 설정 창을 연다. XCTest 호스트면 아무것도 하지 않는다 |
| `launch(in: .application)` | `settings.load()` → `permission.refresh()` → `launchAtLogin.refresh()` → `runtime.start(with:)` → 로그인 항목 상태 미러 시작. 두 번째 호출은 무시 |
| 시작 직후 설정 창 | 손쉬운 사용 권한이 없으면 연다(로그인 항목 실행 포함. 권한 없이는 동작하지 않으므로). 메뉴 막대 아이콘을 숨겼으면 로그인 항목 실행이 아닐 때 연다. 로그인 항목 실행은 시작 Apple Event 의 `keyAEPropData` 가 `keyAELaunchedAsLogInItem` 인지로 판별한다(`SMAppService.mainApp` 실행에서 실리는지는 실기 확인 항목). 첫 탭이 일반 탭이고 권한 영역이 첫 화면에 보인다 |
| 설정 변경 | `model.settings` 의 setter 가 값이 바뀌었을 때만 `save` 와 `runtime.apply` 를 부른다. `launch` 전에는 저장·적용하지 않는다(테스트 호스트에서 사용자 파일을 건드리지 않게) |
| `applicationShouldHandleReopen` | 설정 창을 연다. 아이콘을 숨긴 사용자가 실행 중인 앱의 설정에 돌아오는 길이다(앱이 꺼져 있었으면 위의 시작 직후 규칙이 연다) |
| `applicationWillTerminate` | `shutdown()` = `runtime.stop()` + `settings.flush()` |

### 2.2 설정 값

- `AppModel.settings` 는 계산 속성이고 실제 값은 추적되는 `storedSettings` 에 있다. 뷰는 `@Bindable` 로 `$model.settings.recognition.tapDuration` 처럼 바로 묶는다. 매 쓰기가 저장과 적용으로 이어지고, 저장은 저장소가 250ms 단위로 합친다.
- 기본 바인딩이 없으므로(아키텍처 2.6) 제스처·문자 탭의 기본값 복원은 "모두 지우기…" 로 바꿨다. 확인을 거쳐 그 탭의 바인딩 표만 빈 표로 대입한다. 맨 위·아래로 스크롤하는 키(`ActionOptions`)와 문자 제스처 옵션(`CharacterRecognitionSettings`)은 지우지 않고 기본값 복원도 두지 않는다. 값이 두 개, 체크박스 네 개라 화면에서 바로 고를 수 있고, "모두 지우기" 가 다른 옵션까지 몰래 바꾸지 않게 하려는 것이다. 인식 탭의 기본값 복원(`restoreRecognitionDefaults`)은 그대로다(슬라이더 기본값은 눈으로 맞추기 어렵다).
- 로그인 항목: 토글은 `launchAtLogin.state.isOn` 을 읽고 `setEnabled` 를 부른다. 시스템 상태가 단일 출처다. `AppModel` 은 `Observations`(macOS 26)로 `state.isOn` 을 지켜보다 `preferences.launchAtLogin` 미러를 맞춘다(컨트롤러의 400ms 지연 새로고침도 따라간다).
- 검지·약지 간격 자동 설정: 시트가 나타나면 `beginIndexRingDistanceCalibration()` 이 `isEnabled = false` 인 저장하지 않은 사본을 `apply` 한다. 이 동안 다른 설정이 바뀌어도 적용은 사본 규칙을 따른다. 시트가 사라지면 `endIndexRingDistanceCalibration(measuredDistance:)` 가 저장된 설정을 다시 `apply` 하고, 적용을 눌렀으면 측정값을 저장한다(아키텍처 2.8).

### 2.3 상태 표시

- `GestureActivityStatus` 우선순위: 꺼짐 → MultitouchSupport 없음 → 트랙패드 없음 → 손쉬운 사용 권한 없음 → 프레임 미수신(`framesNotReceived`) → 트랙패드 제스처 꺼짐 → 켜짐. 메뉴 첫 줄과 메뉴 막대 아이콘(`hand.tap`, `hand.raised.slash`, 주의 필요 시 `exclamationmark.triangle`)에 쓴다.
- 일반 탭의 트랙패드 상태는 `runtime.status`(가용성, 기기, 마지막 인식 제스처)와, 일반 탭이 보이는 동안 `runtime.touchFrames()` 를 읽어 만든 `TouchActivity`(받은 프레임 여부, 기기별 `isInContact` 접촉 수의 합)다. 값이 바뀔 때만 상태를 갱신해 125 Hz 프레임마다 다시 그리지 않는다. 읽기(`.task`)는 탭을 바꾸면 취소되고, 창을 닫으면 컨트롤러가 창을 놓아 뷰가 사라지면서 취소된다. 창을 닫기만 하고 재사용하면 `.task` 가 취소되지 않는다(스크래치 실험으로 확인).
- 시스템 제스처와 겹침 영역의 "겹치는 시스템 제스처를 끄거나…" 안내는 겹침이 있을 때만 보인다. "트랙패드 설정 열기" 는 늘 보인다.
- 권한 영역에는 `runtime.status.isEventTapActive` 를 "클릭·스크롤 처리" 로 보이고, 플랫폼 노트 b3 에 따라 "권한을 끄기 전에 먼저 종료" 안내를 둔다.

### 2.4 프리셋 내보내기·가져오기

- 제스처 탭과 문자 탭 아래 막대에 같은 `BindingPresetButtons`("프리셋 가져오기…", "프리셋 내보내기…")를 둔다. 프리셋은 두 탭의 바인딩 표를 함께 담으므로(아키텍처 2.6) 어느 탭에서 해도 결과가 같다.
- 내보내기: `GestureSettings.bindingPreset.encodedData()` 를 `BindingPresetExportFile`(`Transferable`, `DataRepresentation` `.json`)에 담아 `fileExporter`(저장 패널)로 쓴다. 기본 이름은 현지화한 "FourGesture 프리셋" 이고 확장자는 패널이 붙인다. 바인딩이 하나도 없으면 버튼이 꺼진다. 쓰기 실패는 "프리셋을 내보내지 못했습니다" 알림에 시스템 오류 문구를 보인다.
- 가져오기: `fileImporter`(열기 패널, `.json`) → `BindingPresetFile.read(from:)` 가 최대 4 MiB + 1 바이트만 읽어 넘으면 `.tooLarge`, 파일을 열거나 읽지 못하면 `.unreadable`, 디코드 오류는 `.notAPreset`·`.newerFormatVersion` 으로 돌려준다. 성공하면 `BindingPresetImport`(프리셋, 버린 항목 수)를 확인 대화상자에 보인다.
- 확인 대화상자 "프리셋을 가져올까요?": 지금 지정한 동작이 모두 바뀌고 다른 설정은 그대로라는 문단, 트랙패드 지정 수·문자 지정 수(모든 앱과 앱별 바인딩 합)·앱별 항목 수, 버린 항목이 있으면 그 수, 사용자 동작(키보드 단축키, 앱 실행, 파일 열기, 웹사이트 열기. `GestureAction.isCustom`)이 있으면 그 수와 "파일 열기는 스크립트도 실행할 수 있으니 믿을 수 있는 곳에서 받은 프리셋만 가져오세요" 경고. "가져오기"(destructive)를 누르면 `model.settings.bindingPreset = preset` 으로 대입한다. 일반 설정 변경과 같은 setter 라 저장과 런타임 적용이 함께 일어난다.
- 실패 알림은 `BindingPresetFailure`(`LocalizedError`)의 `errorDescription`(제목)과 `failureReason`(이유)을 쓴다. 실패하면 바인딩을 바꾸지 않는다.
- 패널 modifier 는 각 버튼에 따로 붙인다(가져오기 버튼에 `fileImporter` 와 확인 대화상자, 내보내기 버튼에 `fileExporter`, 바깥 `HStack` 에 실패 알림). 같은 화면의 `BindingTableEditor` 도 `fileImporter` 를 쓰므로 같은 뷰에 같은 종류의 표시 modifier 가 겹치지 않게 했다. 2026-12-13 실제 설정 창에서 확인한 결과 두 탭 모두 다섯 선택기(프리셋 가져오기·내보내기, "다른 앱…", 행의 "앱 실행…"·"파일 열기…")가 차례로 열리고 닫혔다. 서로 막는 것은 없었다(8절 `SettingsWindowPresetPanelTests`).
- 테스트: 파일 읽기·크기 상한·실패 분류·개수·문단 구성은 `BindingPresetTests`, 저장·적용 경로는 `AppModelTests.testImportedPresetReplacesOnlyTheBindingsAndIsSavedAndApplied`, 형식과 관대한 디코드는 GestureCore 의 `GestureBindingPresetTests`, 실제 창의 패널·대화상자 표시는 `SettingsWindowPresetPanelTests`(환경 변수가 있을 때만, 8절).
- 저장 패널의 확장자: SwiftUI 가 만든 저장 패널은 `allowedContentTypes = [public.json]` 이고 기본 이름에 확장자를 넣지 않는다. 확장자를 붙이는 것은 패널이다(헤더: 사용자가 확장자를 주지 않으면 첫 형식의 확장자를 쓴다). 스크래치 실험에서 같은 SwiftUI 패널을 로컬 패널로 띄워 저장하자 "FourGesture 프리셋.json" 이 되었고 다시 가져올 수 있었다. 실제(원격) 패널의 "저장" 은 프로그램으로 누를 수 없어 `ui-manual-checks.md` 에 남겼다(`platform-notes.md` j절).

## 3. 화면 구성

창: 780 x 600 고정 콘텐츠, 툴바 탭 5개(일반 `gearshape`, 제스처 `hand.tap`, 문자 `scribble.variable`, 인식 `slider.horizontal.3`, 정보 `info.circle`). macOS 26 의 기본 설정 창(툴바 탭 + 그룹 Form)을 따른다. 27 전용 API 는 쓰지 않았다.

| 탭 | 내용 |
| --- | --- |
| 일반 | FourGesture 사용, 트랙패드 제스처 사용 / 로그인 시 열기(상태 문구, 다시 확인, 승인 대기 시 시스템 설정), 메뉴 막대 아이콘(숨긴 뒤 다시 실행하면 설정 창이 열린다는 안내) / 손쉬운 사용 권한(상태, 권한 요청, 시스템 설정 열기, 다시 확인, 클릭·스크롤 처리, 끄기 전 종료 안내) / 트랙패드(상태, 기기와 크기, 터치 입력 수신, 지금 닿은 손가락, 마지막 인식 제스처) / 시스템 제스처와 겹침(목록, 트랙패드 설정 열기) / 진단(로그 수준) |
| 제스처 | 왼쪽: "모든 앱" + 앱 항목 목록(아이콘, 삼상 체크박스, `+` 메뉴 = 실행 중인 앱 + 다른 앱…, `-` = 선택한 앱 지우기). 오른쪽: 앱 항목이면 "지정하지 않은 모든 제스처" 행, 이어서 계열별 32개 행(체크박스, Jitouch 영문 이름, 현지화한 설명, 액션 선택기). 아래: 맨 위·아래로 스크롤하는 키(Home/End, ⌘↑/⌘↓), 프리셋 가져오기…, 프리셋 내보내기…, 모두 지우기…(바인딩이 없으면 꺼짐). 바인딩 표가 비어 있으면 목록 맨 위에 "아직 지정한 동작이 없습니다. 제스처마다 동작을 고르거나 프리셋을 가져오세요." 안내 |
| 문자 | 위: 문자 제스처 사용, 획 보기, 두 손가락 그리기, 한 손가락 그리기. 가운데: 제스처 탭과 같은 편집기(글자 25개, 방향 14개. 방향은 화살표 기호로 설명). 아래: 최전면 앱 기준 안내, 프리셋 가져오기…, 프리셋 내보내기…, 모두 지우기…. 빈 표 안내는 제스처 탭과 같다 |
| 인식 | 탭 시간(0.10~0.40초, 0.03 간격), 민감도(4~10, 6/9 간격), 쓰는 손, 검지·약지 간격(10~45%, 1% 간격, 초기화, 자동 설정…), 기본값 복원 |
| 정보 | 아이콘, 이름, 버전(빌드), 한 줄 설명 |

메뉴 막대 메뉴: 상태 문구(비활성 항목), FourGesture 끄기/켜기, 설정…(⌘,), FourGesture 종료(⌘Q). 설정 항목 이름은 macOS 13 이후 표준(설정… / Settings… / 設定…)을 따른다.

## 4. 바인딩 편집 규칙

`GestureBindingTable` 확장(`Sources/Tools/Gestures/Features/Bindings/GestureBindingTable+Editing.swift`)이 편집을 모두 맡고 `GestureBindingTableEditingTests` 가 고정한다.

| 선택 | 모든 앱 | 앱 항목 |
| --- | --- | --- |
| 모든 앱 설정 사용 | 없음 | 그 앱의 바인딩 삭제(전역 또는 unassigned 로 넘어감) |
| 동작 안 함 | 바인딩 삭제 | `.none` 바인딩(전역을 가림) |
| 내장 액션, 사용자 액션 | 바인딩을 만들거나 바꾸고 켠다 | 같음 |

- 액션을 고르면 그 행은 켜진다. 바인딩이 없는 행의 체크박스는 비활성이다(켤 대상이 없다).
- "지정하지 않은 모든 제스처" 체크박스는 `UnassignedGesturesEntry` 를 만들거나 `isEnabled` 를 바꾼다. 끈 항목은 지우지 않고 꺼진 채 남긴다(삼상 계산에서 "일부" 로 보이게).
- 삼상: 그 범위의 바인딩 `isEnabled` 와 (앱이면) unassigned 항목을 모은다. 모두 켜짐이면 전체, 하나라도 켜짐이면 일부, 그 외(빈 경우 포함)는 없음. 클릭하면 전체일 때 모두 끄고, 아니면 모두 켠다.
- 앱 추가는 bundle id 가 같으면 무시한다. 앱을 지우거나, 모두 지우거나, 프리셋을 가져와 선택한 앱이 사라지면 "모든 앱" 을 보인다. 사이드바 선택도 화면에 보이는 범위(`BindingTableEditor.displayedScope`)에 묶여 있어 이때 "모든 앱" 행이 강조되고 "−" 가 꺼진다.

## 5. 액션 선택기

`ActionPickerOptions`(테스트: `ActionPickerOptionsTests`)

- 내장 액션은 `BuiltInActionCategory` 순서의 구획으로 보인다(탭과 앱, 편집, 윈도우, 시스템, 스크롤, 마우스, 미디어, 실행, 모드).
- `GestureAction.isAllowed(for:)` 를 따른다. One-Fix One-Slide 는 창 이동/크기 조절만, 가장자리 스크롤은 자동 스크롤만, 그 밖에는 모드 액션을 뺀 전부다.
- 문자 제스처는 `isOfferedForCharacterGestures` 인 것만 보인다.
- 커서 위의 탭 선택은 범위가 Safari(`com.apple.Safari`) 앱 항목일 때만 보인다.
- 지금 바인딩된 값은 목록에 없어도 항목으로 남긴다(선택이 비지 않게).
- 선택기는 제스처 이름을 레이블로 받는다. 화면에서는 숨기고(`labelsHidden`) VoiceOver 가 "<제스처 이름>, 팝업 버튼, <액션>" 으로 읽게 한다.
- 사용자 액션: 키보드 단축키…(기록 시트), 앱 실행…(앱 선택 패널), 파일 열기…(파일·폴더 선택 패널), 웹사이트 열기…(주소 시트. 앞뒤 공백을 지우고 `://` 가 없으면 `http://` 를 붙인다. 계약 `GestureAction.openURL` 설명을 따름). 모드 제스처에는 보이지 않는다.
- 단축키 기록: 로컬 키 이벤트 모니터. Esc 는 기록을 멈춘다. 수정 키 기호 순서는 fn ⌃ ⌥ ⇧ ⌘. 화살표·F 키·Home/End 처럼 시스템이 항상 `.function` 플래그를 싣는 키는 fn 을 기록하지 않는다. 키 이름은 현재 ASCII 호환 자판에서 그 키가 수정 키 없이 내는 문자(`ASCIIKeyboardLayout`, `UCKeyTranslate`. 한글 입력 상태에서도 영문 글자)를 대문자로 저장하고, 실패하면 이벤트의 수정 키 없는 문자를 쓴다. Return·Tab·화살표·F 키 등은 저장 값과 무관하게 기호로 보인다. 스페이스는 현지화한 이름이다.
- 앱 이름은 실행 중인 앱의 `localizedName` 이나 앱 번들의 표시 이름(`.app` 제거)이다.

## 6. 오버레이 (`GestureFeedbackOverlay`)

- 패널 세 개(그리기, Move/Resize 표시기, 실패 알림)는 모두 테두리 없는 `NSPanel`(`.nonactivatingPanel`), 투명 배경, 그림자 없음, `ignoresMouseEvents = true`, `hidesOnDeactivate = false`, 레벨 `.statusBar`, 모든 Space 와 전체 화면 보조 창으로 둔다. 마우스 입력을 가로채지 않고 앱을 활성화하지 않는다. 마우스를 통과시키므로 커서 아래 앱·창 판정(`WindowOwner`, `system-design.md` 3.1절)은 패널을 건너뛰고 그 아래 창을 고른다. `WindowOwnerTests` 가 `GestureFeedbackOverlay.makePanel(contentView:)`(이 때문에 `private` 이 아님)로 만든 실제 패널로 확인한다. 패널 설정을 바꿔 마우스를 받게 하면 이 테스트가 실패해야 한다.
- 그리기: `.began` 에서 `NSEvent.mouseLocation` 이 있는 화면의 보이는 영역 가운데에 550 x 400 패널을 놓고, 끝날 때까지 그 화면에 둔다. 경로는 정규화 좌표를 패널 안쪽 28pt 여백에 맞춰 y 를 뒤집어 그린다(흰 반투명 14pt 위에 붉은 8pt). 힌트는 72pt 붉은 반투명 글자, 인식 실패 힌트는 `?`. `.ended`/`.cancelled` 에서 바로 숨긴다. 획 보기를 끄면 배경과 힌트만 보인다. 이 설정은 `AppDelegate` 가 `overlay.showsStrokes` 클로저로 `model.settings` 를 읽게 묶는다(계약 `init()` 에 인자가 없으므로).
- 표시기: 44pt 사각형, 커서 오른쪽 아래 18pt. 이동 `arrow.up.and.down.and.arrow.left.and.right`, 크기 조절 `arrow.up.left.and.arrow.down.right`.
- 실패 알림: 커서가 있는 화면 위쪽 가운데(보이는 영역 위 끝에서 48pt), 최대 폭 440pt, 4초 뒤 숨김. 같은 문구는 10초 안에 다시 보이지 않는다(`ActionFailureNoticeThrottle`. 다른 문구는 바로 바꿔 보인다). 크기는 `NSHostingController.sizeThatFits(in:)` 에 폭 440 을 제안해 구하고 `sizingOptions = []` 로 둔다. 기본 옵션은 글자를 최소 폭으로 접어 잰 최소 크기를 창에 걸어 패널이 화면 높이만큼 커진다(스크래치 측정: 최소 높이 1409pt).

## 7. 문자열

- `Localizable.xcstrings`: 한국어 원문 키, en·ja 번역 253개(2026-12-13 프리셋·모두 지우기 문구 21개 추가, 제스처·문자 탭 기본값 복원 문구 4개 삭제. `SWIFT_EMIT_LOC_STRINGS=YES` 빌드로 코드 키와 Localizable 253개, Core 8개 일치 확인). 개수 문구는 복수형 변형 없이 "트랙패드 지정 %lld개" / "Trackpad assignments: %1$lld" / "トラックパッドの割り当て: %1$lld件" 처럼 쓴다(`LocalizationCatalogTests` 가 `stringUnit` 만 읽는다). 제스처 이름(트랙패드 32개, 문자 39개)과 "Home / End", "⌘↑ / ⌘↓" 는 현지화하지 않는다(`Text(verbatim:)`). Launchpad 액션은 "앱 / Apps / アプリ" 다.
- 프로젝트는 `SWIFT_EMIT_LOC_STRINGS = NO` 라 빌드가 카탈로그를 바꾸지 않는다. 키를 더하거나 고치면 스크래치 경로로 `SWIFT_EMIT_LOC_STRINGS=YES` 빌드를 해 `*.stringsdata` 의 `Localizable` 키를 모으고, 카탈로그 키 집합과 정확히 같은지 확인한다(이번 작업에서 236개 일치 확인).
- `LocalizationCatalogTests` 는 `Localizable.xcstrings` 와 `Core.xcstrings` 두 카탈로그의 모든 항목에 en·ja `translated` 값이 있고 형식 지정자 종류·개수가 키와 같은지 검사한다.
- 3단계 리뷰에서 바꾼 문구: "다시 녹화"·"녹화를 멈춥니다" → "다시 기록"·"기록을 멈춥니다"(키 입력에는 "기록", en·ja 는 이미 Record·記録), "로그인 시 실행" → "로그인 시 열기"(macOS 시스템 설정 용어, en·ja 는 이미 Open at Login·ログイン時に開く), 메뉴 "설정 열기…" → "설정…"(Settings…, 設定…), Hide 의 ja "隠す" → "非表示", 터치 입력 "받는 중" → "받음"(Received, 受信済み. 첫 프레임 뒤 다시 바뀌지 않는 값이라), "이 macOS 에서 트랙패드 입력을 읽을 수 없음/없습니다." → "이 버전의 macOS 에서…"(en 제목 "…on This Version of macOS"). 키 수는 236개 그대로이고 `SWIFT_EMIT_LOC_STRINGS=YES` 빌드로 코드 키와 카탈로그 키가 Localizable 236개, Core 8개로 같음을 다시 확인했다.
- 아직 정하지 않은 관례(사용자 결정 필요): 창/윈도우 용어 통일, 라틴 문자와 가나·한자 사이 띄어쓰기와 한국어 조사 띄어쓰기(두 카탈로그가 서로 다르고 macOS 관례와도 다르다). `docs/memory/integration-notes.md` 10절.
- 앱 번들에는 ko.lproj 가 없지만 `CFBundleLocalizations` 에 ko 가 있어 한국어 사용자(언어 목록 ko, en)는 ko 로 해석되고 키(한국어 원문)를 본다. 빌드 산출물로 `Bundle.preferredLocalizations(from:forPreferences:)` 결과를 확인했다.

## 8. 화면 검증 방법

`Tests/App/SettingsWindowCaptureTests` 는 환경 변수가 있을 때만 실행된다. 테스트 호스트(방금 빌드한 Debug 앱)에서 실제 `SettingsWindowController` 창과 개별 뷰를 투명도 0, 마우스 무시 상태로 띄우고 `cacheDisplay` 로 자기 창만 그려 PNG 로 저장한다. 화면 전체 캡처와 입력 조작은 하지 않는다.

```sh
TEST_RUNNER_FOURGESTURE_UI_CAPTURE_DIRECTORY=<스크래치>/captures/ko \
  xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug \
  -derivedDataPath <스크래치>/dd-app -destination 'platform=macOS' \
  -only-testing:FourGestureTests/SettingsWindowCaptureTests -testLanguage ko -testRegion KR test-without-building
```

결과 폴더의 `build-info.txt` 에 번들 경로, 실행 파일 수정 시각, 언어가 남는다. 메뉴 막대 메뉴(`NSMenu`)는 이 방식으로 그릴 수 없어 문자열만 일반 뷰로 확인하고, 상호작용은 `docs/quality-assurance/ui-manual-checks.md` 에 둔다.

`Tests/App/SettingsWindowPresetPanelTests` 는 실제 `SettingsWindowController` 창의 문자·제스처 탭에서 파일 선택기와 확인 대화상자를 연다. 환경 변수 `FOURGESTURE_UI_PANEL_CHECK` 가 있을 때만 돈다(값은 아무것이나).

```sh
TEST_RUNNER_FOURGESTURE_UI_PANEL_CHECK=1 \
  xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug \
  -derivedDataPath <스크래치>/dd-app -destination 'platform=macOS' \
  -test-timeouts-enabled YES -default-test-execution-time-allowance 120 \
  -only-testing:FourGestureTests/SettingsWindowPresetPanelTests -testLanguage ko test-without-building
```

- 확인하는 것: 탭마다 "프리셋 가져오기…"(열기 패널, `.json`), "프리셋 내보내기…"(저장 패널, `.json`, 기본 이름 "FourGesture 프리셋"), "+" 메뉴의 "다른 앱…"(`.application`), 첫 행 선택기의 "앱 실행…"(`.application`)·"파일 열기…"(`.item`, `.folder`), 다시 "프리셋 가져오기…" 가 차례로 창에 시트로 붙고 취소하면 떨어지는지, 취소 뒤 선택기가 원래 동작을 보이는지. 제스처 탭 "모두 지우기…" 확인 대화상자의 제목·문단, 취소하면 그대로이고 "모두 지우기" 를 누르면 트랙패드 바인딩만 비는지.
- 방법: 합성 입력을 post 하지 않는다. `NSApp` 의 `AXEnhancedUserInterface` 를 이 프로세스에서만 켜 SwiftUI 접근성 노드를 만들고 `accessibilityPerformPress` 로 누른다. 메뉴·선택기 항목은 `NSMenu.didBeginTrackingNotification` 에서 고르고 다음 차례에 닫는다. 패널은 `cancel(_:)`, 대화상자는 `NSButton.performClick(_:)` 으로 닫는다. 창과 시트는 alpha 0 이지만 시스템 파일 패널이 아주 잠깐 화면에 보일 수 있다.
- 항상 돌리지 않는 이유: 시스템 파일 패널 서비스(원격 패널)를 띄우고 다른 사람이 쓰는 화면에 잠깐 보이며, 테스트 호스트가 실제 앱과 bundle id 가 같아 패널 상태 키(`NSNav*`, `NSOSP*`)를 사용자 앱의 defaults 도메인에 쓴다. 테스트는 시작 폴더를 임시 폴더로 두고 끝나면 그 키들을 되돌리지만, 테스트가 중간에 죽으면 되돌리지 못한다. CI 러너의 패널 서비스 응답도 보장되지 않는다.
- 확인하지 못하는 것: 원격 패널은 `ok(_:)` 가 구현되어 있지 않아 실제로 저장하거나 파일을 골라 열 수 없다. 그래서 가져오기 확인 대화상자, 실패 알림, 저장 파일의 `.json` 확장자는 이 테스트 밖이다(`ui-manual-checks.md`, `platform-notes.md` j절).

## 9. 통합 단계에서 바꿀 지점

1. (3단계 통합에서 완료) `AppDelegate.init` 의 대역 인식기를 `TrackpadGestureRecognizer(configuration:)` 로 바꾸고 `import GestureEngine` 을 더했다(`project.yml` 의 GestureEngine 링크와 함께). 기록은 `docs/memory/integration-notes.md`.
2. `MultitouchAvailability.framesNotReceived` 에서 입력 모니터링이 필요하다고 확인되면 일반 탭 트랙패드 영역에 설정 열기 버튼을 더한다(계약 추가 필요, 아키텍처 2.8).
3. 실기에서 그리기 오버레이의 크기·색, 표시기 위치, 실패 알림 위치와 시간을 조정한다.
4. 견본 바인딩·충돌 안내가 바뀌면 `PreviewAppServices.sample` 과 캡처를 다시 본다. 캡처에는 빈 설치 상태의 제스처·문자 탭(`15-gestures-empty`, `16-characters-empty`)과 프리셋 확인·실패 문구(`17-preset-dialog-text`, 대화상자 자체가 아니라 같은 문자열을 일반 뷰로 그린 것)가 있다.

## 10. 결정과 근거

- 설정 창은 SwiftUI `Settings` 장면 대신 `NSTabViewController` 툴바 창을 직접 만든다. macOS 14 이후 설정 장면을 코드에서 여는 공개 방법은 뷰 안의 `openSettings`/`SettingsLink` 뿐이라, 아이콘을 숨긴 상태의 reopen 에서 열 수 없다. 직접 만든 창은 같은 모양(툴바 탭, `.preference` 스타일)이고 캡처 테스트도 실제 창을 그대로 쓴다.
- 메뉴 막대는 `.menu` 스타일이다. Jitouch 메뉴(켜기·끄기, 설정, 종료)와 같고 시스템 메뉴 모양을 그대로 쓴다.
- 제스처 행은 바인딩 유무와 무관하게 32개를 모두 보인다. 제스처마다 설명을 보여 주라는 요구와, 앱 항목에서 "모든 앱 설정 사용" 으로 전역 상속을 드러내기 위해서다(Jitouch 는 행을 추가하는 방식).
- 삼상 체크박스는 `NSButton`(`allowsMixedState`)을 감싼다. 상태 계산을 테스트한 모델 확장에서 그대로 받기 위해서다. 클릭 직후 버튼이 스스로 다음 상태로 넘어가지 않게 표시 상태를 되돌린 뒤 모델을 바꾼다.
- 실패 알림은 알림 센터가 아니라 HUD 패널이다. 알림 권한 요청이 필요 없고, 권한이 없을 때 반복되는 문구를 직접 합칠 수 있다.
- `launch` 전 설정 변경을 저장하지 않는다. XCTest 호스트로 뜬 앱에서 어떤 경로로든 사용자 설정 파일이 바뀌지 않게 하려는 것이다.
- 검지·약지 간격 자동 설정은 터치마다 두 손가락만 닿은 프레임들의 x 간격 평균을 표본으로 삼고, 결과는 "검지·중지 표본의 최댓값과 검지·약지 표본의 최솟값의 중간" 을 허용 범위로 자른다(사양 8.2 의 의도). 세 손가락 이상이 닿은 터치와 다른 기기 프레임은 버린다.
- 프리셋 가져오기는 병합하지 않고 바인딩 전체를 바꾼다(메인 결정). 확인 대화상자에 개수와 사용자 동작 경고를 보이는 것은 남이 만든 프리셋이 제스처에 임의의 파일·스크립트 실행을 묶을 수 있기 때문이다. 크기 상한 4 MiB 는 모든 앱과 수십 개 앱 항목의 71개 제스처를 모두 지정해도 1 MiB 안팎이라 정상 파일을 막지 않는 값이다.
- 패널은 기존 코드(`BindingTableEditor`)처럼 SwiftUI `fileImporter`·`fileExporter` 를 쓴다. 내보내기 쓰기는 SwiftUI 가 하고, 앱 쪽 로직은 인코딩(`encodedData()`)과 읽기(`BindingPresetFile.read`)만 테스트한다.
