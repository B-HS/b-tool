# 3단계 통합 기록: 엔진 연결과 전체 경로

작성일 2026-12-12. 따로 만든 엔진(`GestureEngine`), 시스템 계층(`Sources/Tools/Gestures/Core`), UI(`Sources/App`, `Sources/Tools/Gestures/Features`)를 한 경로로 연결하고, 터치 프레임에서 액션 요청까지를 테스트로 고정한 결과다. 계약은 `docs/memory/architecture.md`(개정 3), 엔진은 `engine-design.md`·`engine-review.md`, 시스템은 `system-design.md` 를 따른다.

## 1. 요약

- 앱 타깃이 `GestureEngine` 을 링크하고 `AppDelegate` 가 `TrackpadGestureRecognizer` 를 런타임에 넣는다. 2단계 대역 인식기 `StubGestureRecognizer` 는 지웠다.
- 메인이 승인한 계약 문구 6건을 `architecture.md` 와 GestureCore 문서 주석에 반영했고, 6건 모두 코드가 이미 그렇게 동작함을 코드와 테스트로 확인했다(3절).
- 메인이 정한 동작 변경 3건(창 이동 대기 모드 버림, 세 손가락 스크롤 억제 범위, 엄지와 세 손가락 충돌 안내)을 코드와 테스트로 반영했다(4절).
- 통합에서 드러난 어긋남 1건을 고쳤다. 커서 아래 앱을 터치 시작에만 조회해서, 포인팅으로 다른 앱 위에 온 직후의 터치가 첫 프레임을 이전 앱 구성으로 판정했다. 터치 끝에도 조회한다(5절).
- 전체 경로 테스트 30개를 더했다(`Tests/Gestures/Integration` 29개, `MultitouchBridgeTests` 1개). 앱 테스트 175개(1개 건너뜀), 패키지 테스트 183개 모두 통과.
- 실기 프레임은 이번에도 받지 못했다(6절). 좌표 방향·상태 번호·임계값은 여전히 미검증이다.

## 2. 연결한 지점

| 지점 | 변경 |
| --- | --- |
| `project.yml` | 앱 타깃 의존에 `GestureKit` 의 `GestureEngine` product 추가 |
| `Sources/App/AppDelegate.swift` | `import GestureEngine`, `GestureRuntime(presenter: overlay) { TrackpadGestureRecognizer(configuration: $0) }` |
| `Sources/Tools/Gestures/Core/Multitouch/StubGestureRecognizer.swift` | 삭제. 쓰던 테스트는 기존 기록용 대역 `PipelineRecordingRecognizer` 로 옮겼고, 대역 자체만 확인하던 `TouchPipelineTests.testStubRecognizerProducesNoGestureEvents` 는 지웠다 |
| `Sources/Tools/Gestures/Core/System/SystemEffects.swift` | 경계 `CursorApplicationLocating` 추가, `SystemEffects.cursorApplication`. 실제 구현은 `CursorApplicationLocator`. 런타임이 AX 조회기를 직접 만들던 것을 경계 뒤로 옮겨, `.touchBegan` 경로를 테스트에서 실제 AX 없이 재현한다 |
| `Sources/Tools/Gestures/Core/Multitouch/TouchPipeline.swift`, `TouchPipelineOutput.swift` | `.touchEnded` 추가(5절) |
| `Sources/Tools/Gestures/Core/System/GestureRuntime.swift` | `.touchEnded` 에서도 커서 앱 조회, 조회기는 `effects.cursorApplication` |

`Sources/Tools/Gestures/Core` 는 여전히 GestureEngine 을 import 하지 않는다. GestureEngine 을 아는 곳은 `AppDelegate` 와 테스트뿐이다.

## 3. 계약 문구 반영과 코드 대조

| # | 문구 | 반영 위치 | 코드 확인 |
| --- | --- | --- | --- |
| a | `assessScroll` 은 기한을 정산하지 않고 인식기의 최신 timestamp 에 영향을 주지 않는다. 그 밖의 호출은 timestamp 가 기한 이상이면 먼저 판정을 끝낸다 | `GestureRecognizer` 문서 주석(프로토콜 설명, `nextDeadline`, `assessScroll`), 아키텍처 2.7 | `TrackpadGestureRecognizer.assessScroll` 은 `settleDeadlines`·`observe` 를 부르지 않는다. 나머지 호출은 모두 먼저 `settleDeadlines(at:)`. 엔진 테스트 `SideScrollTests.testScrollAssessmentDoesNotSettleDeadlinesOrMoveTime`. 파이프라인은 스크롤 timestamp 도 clamp 하므로 파이프라인의 최신 값은 스크롤로 움직인다. 이후 호출이 그 시각 이상으로 clamp 될 뿐 단조성은 그대로라 바꾸지 않았고 문서에 적었다 |
| b | `ClickAssessment.events` 는 disposition 과 무관하게 항상 순서 채널로 | `ClickAssessment` 문서 주석(규칙 1, `events`), 아키텍처 2.4 규칙 1 | `TouchPipeline.buttonDown` 이 결정 전에 `state.emit(assessment.events)`. `.suppress` 경로는 `TouchPipelineTests.testSuppressedClickReportsAssessmentEventsBeforeDeciding`, `.pass` 경로는 새 `ClickPathTests.testClickSettlingADeferredFourFingerTapPassesAndRunsTheTap` |
| c | 문자 x 가 `availableGestures` 에 없으면 `.ended(x)` 뒤에 `.discrete` 가 오지 않는다. `.ended(nil)` 만 인식 실패 | `GestureEvent`·`CharacterDrawingEvent.ended` 문서 주석, 아키텍처 2.3 | `TrackpadGestureRecognizer.recognizeCharacterDrawing`. 런타임은 `.ended(x)` 를 표시기에만 넘긴다. `ContinuousGesturePathTests.testUnboundCharacterEndsTheDrawingWithoutAction` |
| d | 한 손가락 그리기는 `.began(.oneFinger, path: [])` 바로 뒤 같은 호출에서 `.extended(point)` | `CharacterDrawingEvent.began` 문서 주석, 아키텍처 2.3 | 엔진 `CharacterDrawingTests.testOneFingerDrawingBeginsWhenTheSecondFingerLifts`. 런타임 순서(저장 → 표시 → 숨김 → 시작점 표시)는 `ContinuousGesturePathTests.testOneFingerDrawingHidesTheCursorBeforeTheFingerMovesIt` |
| e | One-Fix 탭 대기 중 클릭 억제는 왼쪽 버튼에만 | `GestureRecognizer.buttonDown` 문서 주석, 아키텍처 2.4 | `click.button == .left` 조건. 엔진 `OneFixGestureTests.testOnlyLeftButtonIsClaimedWhileTapIsPending`, 파이프라인 경유 `ClickPathTests.testPendingOneFixTapClaimsOnlyTheLeftButton` |
| f | 브리지는 모든 기기의 마지막 빈 프레임을 빠짐없이 전달하고, 기기 목록을 다시 만들 때 `reset()` | `GestureRecognizer.process`·`reset` 문서 주석, 아키텍처 2.1 | `MultitouchBridge.receive` 는 등록된 기기의 프레임을 접촉 수와 무관하게 넘긴다(`MultitouchRecord.frame` 은 `count == 0` 이면 빈 프레임). 새 `MultitouchBridgeTests`. 재생성은 `scheduleDeviceRebuild` → `stopDevices`(기기 중지 → `pipeline.reset()`) → `startDevices` 이고 잠자기·세션 비활성·트랙패드 끔도 `reset()` 을 부른다. 재생성 경로는 `start(with:)` 가 필요해 코드 확인만 했다(테스트 부채) |

## 4. 동작 변경 (메인 결정, `engine-review.md` 10절)

| 번호 | 변경 | 코드 | 테스트 |
| --- | --- | --- | --- |
| 4번 | 창 이동 진입 슬라이드 뒤 `.began` 전에 필터 후 손가락이 0개가 되면 대기 모드를 조용히 버린다 | `WindowManipulationSession.step` 이 대기 중 0개면 `isFinished`. 인식기는 이벤트 없이 계열을 초기화하고, 손가락이 없으므로 다음 터치는 바로 판정한다 | `RecognizerContractTests.testLiftingAllFingersBeforeFirstSingleFingerFrameDropsPendingWindowManipulation`(다음 터치에서 `.began` 없음, 클릭 통과, One-Fix 탭 동작) |
| 7번 | 세 손가락 스크롤 억제는 연속 스크롤에만. 정의: 마지막 프레임의 필터 후 손가락이 정확히 3개이고 Three-Swipe 네 방향 중 하나라도 `availableGestures` 에 있음 | `TrackpadGestureRecognizer.assessScroll` 에 `scroll.isContinuous` 조건 | `SideScrollTests.testScrollDuringThreeFingerContactIsSuppressedOnlyWhenSwipesAreAvailable`(휠 통과 추가), `ClickPathTests.testThreeFingerScrollSuppressionAppliesOnlyToContinuousScrolling` |
| 3번 | 시스템의 엄지와 세 손가락 오므리기·펼치기가 켜져 있으면 겹치는 제스처를 충돌로 안내 | `SystemTrackpadGesture` 에 case 가 이미 있었다(`fourFingerPinch` = 앱, 오므리기, `fiveFingerPinch` = 데스크탑 보기, 펼치기. 이름은 설정 키를 따르고 UI 문자열은 이미 "엄지와 세 손가락"). 계약 파일과 UI 문자열은 바꾸지 않았다. `SystemTrackpadPreferences.overlappingGestures` 에 오므리기 → Three-Swipe-Down·Four-Swipe-Down, 펼치기 → Three-Swipe-Up·Four-Swipe-Up | 겹침 근거: `SystemGestureFalsePositiveTests.testThumbAndThreeFingerPinchEmitsOnlyVerticalSwipes`(엄지·손가락 위치 16가지씩. 엄지가 걸러지면 세 손가락, 아니면 네 손가락 세로 스와이프만 나옴. 핀치·탭은 없음. 탐색 단계에서는 2,000가지 넘는 변형으로 같은 결과). 계산: `SystemGestureConflictTests.testVerticalSwipesConflictWithThumbAndThreeFingerPinchAndSpread` |

1·2·5·6번, 두 손가락 그리기 중 스크롤 억제, 커서 숨김 방식은 바꾸지 않았다.

## 5. 통합에서 고친 어긋남

### 5.1 포인팅 직후 터치의 첫 프레임이 이전 앱 구성으로 판정됨

- 증상: 앱 B 에만 Left-Side Scroll 을 Auto Scroll 로 묶었다. 앱 A 위에서 한 손가락으로 커서를 B 위로 옮긴 뒤 왼쪽 가장자리에 두 손가락을 동시에 대면 자동 스크롤이 시작되지 않았다. 반대로 A 에 바인딩이 있고 B 가 All Unassigned 이면 B 위에서 자동 스크롤이 시작될 수 있었다.
- 원인: 런타임은 커서 아래 앱을 `.touchBegan`(손가락 수 합이 0 → 1 이상)에서만 비동기로 조회한다. 포인팅 터치의 조회는 터치를 시작한 A 위치에서 일어나고, 다음 터치의 조회 결과는 그 터치의 첫 프레임이 처리된 뒤에 온다. Side Scroll 은 손가락 수가 2 로 오른 프레임에서만 진입을 판정하므로, 두 손가락이 같은 프레임에 닿으면 A 의 구성으로 판정되고 이후 프레임에서는 다시 판정하지 않는다.
- 수정: 파이프라인이 손가락 수 합이 1 이상에서 0 이 되는 프레임에서 인식기 결과 뒤에 `.touchEnded` 를 보내고, 런타임은 이때도 커서 앱을 조회한다. 포인팅을 끝낸 위치(B)가 다음 터치 전에 구성에 들어간다. 조회 비용은 터치당 한 번 늘어난다. 계약(아키텍처 4절 8번 "최소한 0 에서 1 로 바뀔 때")의 범위 안이고 문구를 고쳤다.
- 회귀 테스트: `BindingScopePathTests.testApplicationReachedByPointingAppliesFromTheFirstFrameOfTheNextTouch`(수정 전 실패 확인), `TouchPipelineTests.testTouchBoundariesSpanEveryDevice`, `testOutputsKeepCallOrderAndSkipEmptyResults`.
- 남은 경우: 외장 마우스로 커서를 옮긴 직후의 첫 터치는 여전히 이전 조회 결과로 첫 프레임을 판정한다. MT 스레드에서 동기 AX 조회를 하지 않는 한 없앨 수 없다(시스템 테스트 부채).

### 5.2 테스트 가능성

- 런타임이 `CursorApplicationLocator` 를 직접 만들어서 `.touchBegan` 을 받는 어떤 테스트도 실제 AX 히트 테스트를 부르고, 그 결과(테스트 실행 중 실제 커서 아래 앱)가 비동기로 맥락을 덮어썼다. 경계로 옮겨 테스트가 고정된 결과를 준다.

## 6. 전체 경로 테스트 (`Tests/Gestures/Integration`, XCTest)

### 6.1 구성

- `IntegrationHarness`: 실제 `GestureRuntime` 내부 생성자에 기록용 대역을 넣는다. 런타임 경계(창 조작, 자동 스크롤, 그리기 커서, 표시기, 커서 앱 조회)는 `RuntimeRecordingEffects`, 액션은 실제 `GestureActionPerformer` 에 `RecordingActionEffects`(키·클릭·AX 창·시스템 명령 기록, 권한 있음으로 가정)를 넣는다. `makeEffects` 로 받은 파이프라인에 `TouchFrameScript` 프레임을 한 장씩 넣고, 순서 채널 출력을 그대로 `runtime.handleOutput` 에 넘긴다. `.touchBegan`·`.touchEnded` 뒤에는 런타임의 커서 앱 조회가 끝날 때까지 기다린다.
- 인식기는 `DelimitedTrackpadGestureRecognizer` 다. 모든 호출을 실제 `TrackpadGestureRecognizer` 에 그대로 넘기고, `advance(to:)` 결과 끝에만 구분 표시 이벤트를 붙인다. 하네스는 매 입력 뒤 `advance(to: -∞)`(clamp 되어 엔진에는 이미 본 시각이라 아무 일도 없음)를 불러 구분 표시까지 채널을 읽는다. `AsyncStream` 은 비었는지 기다리지 않고 알 수 없어서 쓴 방법이다. 구분 표시는 런타임에 넘기지 않는다.
- 스크립트 시계는 `systemUptime + 1,000,000` 초에서 시작한다. 파이프라인 타이머가 테스트 중에 울리지 않으므로 시간 판정은 하네스의 `advance(by:)` 나 다음 입력으로만 일어나 결과가 결정적이다.

### 6.2 목록

| 파일 | 테스트 | 확인하는 것 |
| --- | --- | --- |
| `JitouchDefaultBindingPathTests` (2026-12-13 `DefaultTrackpadBindingPathTests` 에서 이름 변경) | `testEveryJitouchDefaultTrackpadBindingIsCoveredHere` | 테스트용 표 `GestureBindingTable.jitouchDefaults`(v0.1.0 의 기본 바인딩, `Tests/Gestures/Core/Support/JitouchDefaultBindings.swift`)가 아래 9개와 같음. 앱에는 기본 바인딩이 없고 `IntegrationHarness` 는 설정을 반드시 받는다 |
| | `testOneFixLeftTapSelectsPreviousTab` | Ctrl+Shift+Tab, 활성화 없음 |
| | `testOneFixRightTapSelectsNextTab` | Ctrl+Tab |
| | `testOneFixOneSlideRequestsWindowMove` | 창 조작 시작(이동) 요청, 키 없음 |
| | `testOneFixTwoSlideDownClosesTabUnderCursor` | 창 활성화 + Cmd+W |
| | `testOneFixPressTwoSlideDownQuitsAndReleasesTheHeldButton` | 세 손가락 클릭은 바인딩 없어 통과, 활성화 + Cmd+Q + 왼쪽 버튼 업 |
| | `testQuitIsNotSentToTheFrontmostAppWhenNoWindowUnderTheCursorActivates` | 활성화가 실패하면 Cmd+Q 와 버튼 업을 보내지 않음(3단계 리뷰, 10절) |
| | `testTwoFixIndexDoubleTapRefreshes` | 활성화 + Cmd+R |
| | `testThreeFingerTapPostsMiddleClick` | 가운데 클릭 post |
| | `testPinkyToIndexZoomsWindowUnderCursor` | 활성화 + 커서 아래 창 줌 |
| | `testIndexToPinkyMinimizesWindowUnderCursor` | 활성화 + 커서 아래 창 최소화 |
| `BindingScopePathTests` | `testApplicationBindingWinsOverGlobalBindingOnlyUnderItsApplication` | 앱 바인딩(One-Fix Right-Tap → Refresh, 전역에 없는 Three-Swipe-Up → Mission Control)이 그 앱 위에서만 이기고, 다른 앱 위에서는 전역(Next Tab)과 무동작 |
| | `testApplicationReachedByPointingAppliesFromTheFirstFrameOfTheNextTouch` | 5.1 회귀 |
| | `testApplicationUnassignedGesturesHideGlobalBindings` | All Unassigned 가 전역의 Three-Finger Tap, Three-Finger Click(클릭 통과), One-Fix One-Slide 를 가리고 앱 자체 바인딩은 동작 |
| | `testTurningEverythingOffProducesNoRequests` | 전체 끔: One-Fix 탭, 세 손가락 탭, 창 이동 진입, Side Scroll, 두 손가락 그리기, 세 손가락 클릭 모두 요청 없음, 클릭 통과 |
| | `testTurningTheTrackpadOffProducesNoRequests` | 트랙패드 끔: 같음 |
| | `testTurningEveryBindingOffLeavesOnlyDrawingFeedback` | 바인딩 끔: 액션·창 조작·자동 스크롤 없음. 문자 인식이 켜져 있으므로 그리기 표시(`.ended(.up)` 로 끝남)만 남는다 |
| | `testTurningEverythingOffEndsAContinuousGestureInProgress` | 창 이동 중 전체 끔 → 종료 요청 |
| `ContinuousGesturePathTests` | `testMoveResizeStartsTogglesAndEndsInOrder` | 시작(이동) → 전환(크기) → 종료가 창 조작 대역에 순서대로 |
| | `testClickDuringMoveResizeIsSwallowedAndEndsTheMode` | 모드 중 클릭은 억제, 종료 요청 |
| | `testCancelFromWindowManipulatorIsAnsweredByTheEngine` | 대역이 cancel 을 부르면 엔진이 `.ended` 로 답해 종료 요청이 오고, 이후 클릭 통과, 손을 뗀 뒤 One-Fix 탭 정상 |
| | `testLeftSideScrollDrivesAutoScrollAndFiltersNativeScrolling` | 자동 스크롤 시작·양수 변화량·종료, 같은 방향 스크롤 통과·반대 억제, 끝난 뒤 통과 |
| | `testTwoFingerDrawingIsPresentedAndRunsTheCharacterAction` | 표시기에 시작(경로 포함)·연장·`.ended(.up)`, 문자 액션 Cmd+C(최전면 기준, 활성화 없음) |
| | `testDrawingHintArrivesThroughTheDeadline` | 0.3초 기한을 `advance` 로 넘기면 `.hinted(.up)` 표시 |
| | `testOneFingerDrawingHidesTheCursorBeforeTheFingerMovesIt` | 커서 저장 → 시작 표시 → 숨김 → 시작점 표시, 끝에 복귀 → `.ended(.up)`, Cmd+C |
| | `testUnboundCharacterEndsTheDrawingWithoutAction` | 계약 c |
| `ClickPathTests` | `testThreeFingerClickFollowsItsBinding` | 바인딩 없음 통과(같은 터치의 세 손가락 탭도 없음), Middle Click 은 제자리 변환, Mission Control 은 억제 + 시스템 명령 |
| | `testClickSettlingADeferredFourFingerTapPassesAndRunsTheTap` | 계약 b 의 `.pass` 경로 |
| | `testPendingOneFixTapClaimsOnlyTheLeftButton` | 계약 e |
| | `testThreeFingerScrollSuppressionAppliesOnlyToContinuousScrolling` | 동작 변경 7번 |
| `Tests/Gestures/Core/MultitouchBridgeTests` | `testEveryFrameOfARegisteredDeviceReachesThePipelineIncludingEmptyOnes` | 계약 f 의 브리지 부분 |

## 7. 실기 확인 결과

| 확인 | 방법 | 결과 |
| --- | --- | --- |
| 실제 터치 프레임 | `docs/utils/probe-multitouch.swift` 를 스크래치에 `swiftc -swift-version 6 -O` 로 빌드해 20초 실행(`--permissions` 없이) | 기기 1개(내장, 156 x 96 mm, ReportInterval 8000µs) 등록·시작·중지 성공. 프레임 0개, 상태 관찰 없음. 사용자가 트랙패드를 쓰지 않았다. 좌표 방향·범위, 상태 번호, 마지막 빈 프레임, 콜백 timestamp 는 대조하지 못해 미검증으로 남긴다(플랫폼 노트 미검증 1번) |
| 통합 Debug 앱 실행 | 빌드한 앱 실행 파일을 터미널에서 7초 실행(`timeout`), 같은 시간 `log stream --predicate 'subsystem == "com.bhs.fourgesture"'` | `multitouch devices=1 trackpads=1 running=1`(런타임 시작과 기기 시작), `event tap installed`, `event tap re-enabled after user input`. 7초 뒤 종료, 남은 프로세스 없음, 크래시 보고서 없음 |

- 터미널에서 직접 띄운 앱은 책임 프로세스(터미널을 띄운 앱)의 손쉬운 사용 권한을 받는다(플랫폼 노트 b1). 그래서 이 실행에서는 활성 이벤트 탭이 7초 동안 설치되어 있었다. 트랙패드 프레임이 없어 인식된 제스처가 없었으므로 합성 이벤트를 post 하거나 클릭을 바꾼 일은 없다. 실행 중 탭이 `tapDisabledByUserInput` 으로 한 번 꺼졌다가 다시 켜졌다(사용자 입력 중 생긴 알림으로 보이며 원인은 확인하지 않았다).
- 실행으로 남은 시스템 상태: 설정 파일은 만들어지지 않았다(실행 뒤 `Application Support/FourGesture` 폴더 없음). 권한 조회가 TCC 에 남긴 기록이 있는지는 확인하지 않았다(조회 주체는 이미 권한이 있는 책임 프로세스로 처리되었다).

## 8. 미검증과 남은 위험

- 실기 프레임 전부: 좌표 방향(y 가 반대면 모든 방향 제스처가 뒤집힘), 상태 번호, 임계값, 마지막 빈 프레임, 클릭과 프레임 도착 순서.
- 엄지와 세 손가락 오므리기·펼치기의 실제 인식 결과(합성 입력 근거). 실기에서 다른 FourGesture 제스처가 나오면 표에 더한다.
- 커서 앱 조회와 첫 프레임의 경쟁(5.1 남은 경우).
- 기기 목록 재생성 경로의 `reset()` 호출은 코드 확인만 했다.
- 하네스는 커서 앱 조회가 다음 프레임 전에 끝나는 이상적인 순서를 쓴다. 실제로는 조회가 몇 ms 걸리는 동안 프레임이 더 처리된다.
- 하네스의 구분 표시 방식은 `advance(to:)` 결과에 표시를 붙이는 테스트 대역에 기대므로, 실제 앱의 타이머 경로(`DispatchSourceTimer` → `advance`)는 `TouchPipelineTests.testTimerCallsAdvanceAtNextDeadline` 만 덮는다.

## 9. 검증 기록

| 명령 | 결과 |
| --- | --- |
| `swift test --package-path Packages/GestureKit --scratch-path <scratch>/spm-integrate` | GestureEngineTests 165개, GestureCoreTests 18개, 실패 0 |
| `swift build --package-path Packages/GestureKit --scratch-path <scratch>/spm-integrate-strict --build-tests -Xswiftc -warnings-as-errors` | 완료, 경고·오류 0줄 |
| `xcodegen generate --spec project.yml` | 성공 |
| `xcodebuild ... -configuration Debug -derivedDataPath <scratch>/dd-integrate CODE_SIGNING_ALLOWED=NO build`(clean 뒤) | BUILD SUCCEEDED, 소스 경고 0(도구 `appintentsmetadataprocessor` 의 AppIntents 미사용 알림 1줄만) |
| `xcodebuild ... -configuration Debug -derivedDataPath <scratch>/dd-integrate -destination 'platform=macOS' test` | TEST SUCCEEDED, 175개 실행, 1개 건너뜀(기존 설정 창 캡처 테스트), 실패 0 |
| `xcodebuild ... -configuration Release -derivedDataPath <scratch>/dd-integrate CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED, 소스 경고 0 |

## 10. 3단계 리뷰 반영

리뷰 3갈래(시스템 안전성·동시성, 사양 대조·첫 실행 경험, 코드 품질·UI·문자열)의 결함을 코드로 하나씩 확인했다. 올라온 결함은 모두 코드상 사실이었다. 고친 것의 증상·원인·해결은 `docs/bug/review-2026-12-12.md` 에 있다. 실기 확인 항목은 `docs/quality-assurance/system-manual-checks.md`, `ui-manual-checks.md` 에 더했다.

### 10.1 고친 것 (요약)

- major 3건: 커서 아래 창 활성화 실패 시 키가 최전면 앱으로 감, 첫 실행에 창·권한 안내 없음, 아이콘 숨김 사용자의 새 실행에 UI 없음.
- minor: 탭 재활성화·설치 때 버튼 상태 맞추기, 인식 끔·트랙패드 없음일 때 탭 제거, MainActor 밖 권한 감시, 화면 잠금 중 액션 생략, 중복 실행 처리, 레코드 개수 상한, 3손가락 드래그 겹침 확대, Open Recently Closed Tab 예외 기준, UI 권한 상태 계속 감시, 설정 창 닫을 때 프레임 구독 끝내기, 액션 선택기 접근성 레이블, 기본값 복원 뒤 사이드바 선택, 겹침 없을 때 안내 숨김, 문자열 7곳, `Core.xcstrings` 카탈로그 검사, 쓰이지 않던 `InertGestureRecognizer`·`GestureRecognizerConfiguration.disabled` 삭제, `runtime` 범주 debug 로그.

### 10.2 기각

| 항목 | 근거 |
| --- | --- |
| `GestureSettings.restoreRecognitionDefaults()` 를 호출부의 `recognition = .defaults` 로 바꾸기 | 쓰이는 코드다(인식 탭의 기본값 복원). 탭마다 하나씩인 복원 함수 세 개(`restoreTrackpadGestureDefaults`, `restoreCharacterGestureDefaults`)와 같은 자리에 두어 탭별 복원 규칙을 한 파일에서 보게 한 것이고 `ui-design.md` 2.2 에 그렇게 적혀 있다. 2026-12-13 기본 바인딩 제거로 제스처·문자 탭의 복원 함수 두 개는 지웠고 인식 탭의 것만 남았다 |
| 첫 실행 개선안 중 "권한 구획을 일반 탭 맨 위로" | 일반 탭의 첫 화면(780 x 600)에 권한 영역이 이미 보인다(세 언어 캡처 `1-settings-general.png`). 설정 창을 여는 것으로 충분하다 |

### 10.3 미룬 것

| 항목 | 이유 |
| --- | --- |
| 설정 쓰기 실패·쓰기 차단·읽기 실패 후 초기화를 UI 에 드러내기(안전성 minor) | `SettingsPersisting` 계약, 일반 탭 UI, 세 언어 문구가 함께 바뀌는 작업이라 작고 안전한 수정이 아니다. 지금은 로그만 남는다 |
| 원시 레코드 레이아웃 점검으로 기기 멈추기(안전성 minor 의 나머지) | 상태 0~7·좌표 범위가 실제로 어떻게 오는지 실기 프레임을 본 적이 없어 점검 기준을 정할 수 없다. 개수 상한만 넣었다 |
| 제스처 탭 행에 충돌 표시(사양 minor) | 행 레이아웃, 문구, 캡처가 바뀌는 UI 추가다. 지금은 일반 탭에만 있다 |
| 메뉴의 상태 줄을 권한 설정 버튼으로(사양 major 2건의 부가 제안) | 시작 직후 설정 창을 여는 것으로 major 는 해결했다. 메뉴 항목 추가는 새 문구가 필요해 미뤘다 |
| 제스처 행 설명이 일찍 줄바꿈됨, 탭마다 다른 여백·버튼 크기·대비(코드 품질 minor 2건) | 액션 열 폭은 `NSPopUpButton` 의 고유 폭 계산에 달려 있어 캡처를 보며 고쳐야 하는 배치 조정이다. 기능 결함이 아니다 |
| 창/윈도우 용어 통일, 두 카탈로그의 띄어쓰기 관례(코드 품질 minor 2건) | 어느 관례로 맞출지 사용자 결정이 필요하다. 리뷰 권장안은 "윈도우"(macOS 한국어 메뉴 관례)와 macOS 띄어쓰기(일본어 라틴 문자 붙임, 한국어 조사 붙임)이고 236개 키 가운데 30개 남짓이 바뀐다. 카탈로그 합치기도 이때 함께 정한다 |
| Core 와 Features 의 중복 구현(자판 조회, 커서 화면 계산, 키 코드 표, Safari bundle id) | 동작 결함이 없는 리팩터링이고 계층 두 곳에 걸친다. 별도 작업으로 한다 |
| `TouchFrameScript` 를 제품 라이브러리에서 분리 | 앱 테스트 타깃은 테스트 호스트(앱 바이너리)의 심볼로 GestureEngine 을 링크한다. 별도 product 로 옮겨 테스트 타깃에 정적으로 링크하면 그 product 가 끌어오는 GestureCore 가 테스트 번들과 앱에 두 번 들어가 타입이 갈린다. 동적 product 로 만들지 등 빌드 구조 결정이 필요하다. 지금은 심볼이 Release 바이너리에 남는다(동작 영향 없음) |

### 10.4 검증

| 명령 | 결과 |
| --- | --- |
| `swift test --package-path Packages/GestureKit --scratch-path <scratch>/spm-fix` | GestureEngineTests 164개(165 - 지운 1개), GestureCoreTests 18개, 실패 0 |
| `xcodegen generate --spec project.yml` | 성공 |
| `xcodebuild ... -configuration Debug -derivedDataPath <scratch>/dd-fix CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED, 소스 경고 0(도구 알림 1줄) |
| `xcodebuild ... -configuration Debug -derivedDataPath <scratch>/dd-fix -destination 'platform=macOS' test` | TEST SUCCEEDED, 186개 실행(175 + 11), 1개 건너뜀, 실패 0 |
| `xcodebuild ... -configuration Release -derivedDataPath <scratch>/dd-fix CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED, 소스 경고 0 |
| `SWIFT_EMIT_LOC_STRINGS=YES` 빌드(`<scratch>/dd-fix-loc`)의 `*.stringsdata` 와 카탈로그 키 대조 | Localizable 236 = 236, Core 8 = 8, 빠진 키·남는 키 없음 |
| `SettingsWindowCaptureTests` ko/en/ja(`test-without-building`) | 세 언어 모두 통과, 캡처를 눈으로 확인(10.5) |
| `actionlint .github/workflows/ci.yml .github/workflows/release.yml` | 오류 없음 |
| `swift build --package-path Packages/GestureKit --scratch-path <scratch>/spm-fix-strict --build-tests -Xswiftc -warnings-as-errors` | 완료, 경고·오류 0줄 |
| Debug 앱을 터미널에서 7초 실행(`timeout`), 같은 시간 `log stream` | `multitouch devices=1 trackpads=1 running=1`, `event tap installed`, 같은 밀리초에 `event tap re-enabled after user input`. 권한은 터미널에서 이어받아 있고 아이콘은 기본값(보임)이라 설정 창은 열리지 않았다. 7초 뒤 종료, 남은 프로세스·크래시 보고서·설정 파일 없음 |

### 10.5 확인하지 못한 것

- 실기 프레임, 권한 철회 때 탭 제거, AX 활성화 실패 처리, 화면 잠금 중 동작, 로그인 항목 실행 판별, 중복 실행 시 다시 열기, 시작 직후 설정 창은 모두 실기 확인 항목이다. 앱은 권한이 있는 상태로 7초 실행해 시작 경로와 탭 설치 조건(트랙패드 1개 → 설치)만 보았다.
- 화면 잠금 판별 키(`CGSSessionScreenIsLocked`)는 잠금 해제 상태에서 없음(거짓)만 확인했다.
- `event tap re-enabled after user input` 은 이번 실행에서도 `event tap installed` 와 같은 밀리초에 한 번 나왔다. 설치 때 `tapEnable(false)` 가 만든 알림이라는 가설과 맞는다(확정은 실기 확인 항목). 이 경로의 버튼 상태 맞추기는 기록된 down 이 없어 아무 일도 하지 않는다.
