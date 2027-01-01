# 시스템 테스트 부채

작성일 2026-12-12. 시스템 1(멀티터치 브리지, 파이프라인, 런타임, 설정, 권한, 로그인 항목, 수명)과 시스템 2(이벤트 탭, 액션, 창 조작, 자동 스크롤, 그리기 커서)에서 자동 테스트로 덮지 못한 항목이다. 설계는 `docs/memory/system-design.md`, 실기 확인 절차는 `docs/quality-assurance/system-manual-checks.md`.

## 자동 테스트로 덮은 것

- [x] 96바이트 합성 레코드 → `TouchFrame` 변환, 상태 0~7 대응, 비접촉 상태도 거르지 않음, 개수 상한 32 (`MultitouchRecordTests`)
- [x] timestamp clamp, 순서 채널 순서, 빈 결과 미전송, 여러 기기에 걸친 `.touchBegan`·`.touchEnded` (`TouchPipelineTests`)
- [x] 등록된 기기의 빈 프레임을 포함한 모든 프레임이 파이프라인에 가고, 등록되지 않았거나 해제된 기기의 프레임은 버려짐 (`MultitouchBridgeTests`)
- [x] 실제 `TrackpadGestureRecognizer` 를 넣은 파이프라인·런타임의 전체 경로: v0.1.0 기본 바인딩 9개(테스트용 표 `jitouchDefaults`), 앱별 바인딩과 All Unassigned, Move/Resize 와 취소, Side Scroll, 문자 그리기, 클릭 결정, 전체·트랙패드·바인딩 끔 (`Tests/Gestures/Integration`, 목록은 `docs/memory/integration-notes.md` 4절)
- [x] 타이머가 `nextDeadline` 이후 시각으로 `advance` 를 부름 (`TouchPipelineTests.testTimerCallsAdvanceAtNextDeadline`)
- [x] 스냅샷 기반 클릭 결정(변환, 억제와 액션 전달, 통과), 맥락 규칙으로 뺀 제스처, 같은 구성의 `configure` 생략 (`TouchPipelineTests`)
- [x] 소비 루프의 짝 방어, 한 손가락 그리기 커서 순서, 이산 액션 해석 (`GestureRuntimeOutputTests`)
- [x] 설정 저장·읽기·합쳐 저장·지연 저장·깨진 파일 백업·관대한 디코드 유지 (`JSONSettingsStoreTests`)
- [x] 시스템 제스처 충돌 계산, 3손가락 드래그의 넓힌 겹침 (`SystemGestureConflictTests`)
- [x] `LaunchAtLoginState(status:)` 변환 (`LaunchAtLoginStateTests`)
- [x] 내장 액션 43개 각각의 단계(키 조합, 클릭, 미디어 키, AX 창 요청, Dock 명령, 실행), 앱별 키 예외, `scrollToEdgeMethod`, 문자 제스처의 최전면 앱·활성화 없음, Press 제스처의 버튼 업, 사용자 액션, 권한 필요 여부, Dock 알림 이름과 대체 실행 표, 미디어 키 번호 (`ActionPlannerTests`)
- [x] 단계 실행 순서, 권한 없음 안내, 권한 없이 되는 단계, Full Screen 키 대체, 실패 안내(동기·스크립트 비동기), 활성화 실패 시 나머지 단계 생략, 화면 잠금 중 생략 (`GestureActionPerformerTests`, 전체 경로 `JitouchDefaultBindingPathTests.testQuitIsNotSentToTheFrontmostAppWhenNoWindowUnderTheCursorActivates`)
- [x] Open Recently Closed Tab 의 Safari 예외는 키를 받는 최전면 앱 기준 (`ActionPlannerTests`)
- [x] 자판 배열 문자 → 키 코드와 ANSI 대체 (`CharacterKeyMapTests`)
- [x] 클릭 짝 맞추기 상태 머신: 통과, 버림, 변환, 버튼별 독립, up 에서 종료, 가운데 변환 여부, 버튼별 기록 지우기 (`ClickRouterTests`)
- [x] 탭 콜백 처리를 실제 `CGEvent`(post 하지 않음)로: 합성 이벤트 거르기, 제자리 가운데·Command 클릭 변환, 억제, 통과, 가운데 변환 중 스크롤 억제, 인식기 판정에 따른 스크롤 억제, 탭 꺼짐 알림 뒤 버튼 상태 맞추기(떼어진 버튼은 엔진에 up 과 기록 삭제, 눌린 버튼은 변환 유지) (`EventTapTests`)
- [x] 좌표 변환, Maximize 계열 프레임, 원래 크기 기억·복귀·사용자 변경 시 삭제, Move 원점, Resize 증분·가장자리 보정·최소 크기 (`WindowGeometryTests`)
- [x] Move/Resize 세션: 커서 추적, 받아들인 크기 기준 증분, 커서 보정, 모드 전환, 창 없음·권한 없음·쓰기 실패·지원하지 않는 모드의 취소, began 없는 이벤트 무시, 표시기 한 번 숨김 (`WindowManipulatorTests`)
- [x] 자동 스크롤 픽셀 변환(나머지 누적, 비유한 값, 범위 제한), began~ended 밖의 변화 무시, 세션별 초기화, 권한 없음 (`AutoScrollerTests`)
- [x] 맥락 규칙 Safari·Firefox·Finder 빈 영역 (`ApplicationContextTests`)
- [x] 커서 아래 앱 조회 규칙(2026-12-13): 자기 프로세스 창이면 AX 조회 없이 맥락 유지, 다른 앱은 AX 조회 없이 bundle id, Finder 만 Finder pid 로 조회, 창·커서 위치가 없으면 unknown, Finder 조회 중 새 요청 건너뜀 (`CursorApplicationLocatorTests`, 조회 경계 대역)
- [x] 창 서버 소유자 판정이 실제 오버레이 패널을 건너뛰고 아래 창을 고름, 마우스를 받는 자기 창은 자기 프로세스 (`WindowOwnerTests`, 테스트 호스트의 실제 창)
- [x] 런타임이 설정의 `actionOptions` 를 액션에 넘김 (`GestureRuntimeOutputTests`)

## 남은 항목

| 항목 | 재현 조건과 방법 | 생략 이유 | 남은 위험 | 실행 시점 |
| --- | --- | --- | --- | --- |
| 실제 터치 프레임의 좌표 방향·범위, 상태 번호, 속도 단위 | 프로브 또는 시스템 1 코드 묶음 실행 파일을 20초 돌리며 손가락 1~3개를 올리고 위·오른쪽으로 민다. 기대: x 오른쪽 증가, y 위쪽(사용자에게서 멀어짐) 증가, 0~1 범위, 상태 3·4·5 관찰 | 시스템 1 작업 시작·끝, 3단계 통합 때 세 번 모두 프레임 0개(트랙패드 미사용) | y 가 반대면 모든 방향 제스처가 뒤집힌다 | 사용자가 트랙패드를 쓸 때(실기 확인 첫 항목) |
| MT 콜백 timestamp 와 `systemUptime` 의 관계 | 확장 프로브의 `uptimeMinusTimestamp` 최소·최대 | 프레임 없음 | 지금은 콜백 진입 시각을 써서 위험 없음. 같은 시계면 지터를 줄일 여지만 있다 | 위와 같음 |
| 권한 없는 앱에서 프레임 수신 | 서명된 앱을 손쉬운 사용·입력 모니터링 없이 실행하고 트랙패드를 만진다. `status.availability` 확인 | 프레임 없음, 권한 변경 금지 | 입력 모니터링이 필요하면 첫 실행에서 아무 제스처도 동작하지 않는다 | 3단계 수동 확인 |
| `framesNotReceived` 판정 | 프레임이 막힌 상태에서 트랙패드로 세 번 스크롤. 기대: `.framesNotReceived`. 외장 마우스만 쓸 때 오판 없음 | 실기 조건을 만들 수 없음 | 전역 스크롤 관찰에 권한이 필요하면 판정이 동작하지 않는다. phase 를 싣는 서드파티 스크롤 합성은 오판할 수 있다 | 3단계 수동 확인 |
| 전역 `NSEvent` 모니터 처리기의 호출 스레드(`FrameReceptionMonitor`) | 스크래치 실행 파일로 `NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel, .mouseMoved])` 를 메인에서 등록하고, 처리기를 `@Sendable` 로 두어 `Thread.isMainThread` 만 센다. 실행 중 다른 앱 위에서 트랙패드로 스크롤하거나 커서를 움직인다. 기대: 모두 메인 스레드 | 사람의 실제 입력이 필요하다. 점검 시각에 사용자가 Mac 을 쓰지 않았고 합성 입력은 금지다. AppKit 디스어셈블리로는 창 서버 연결 알림 처리기가 큐 전환 없이 블록을 부르는 것까지만 확인했다(`docs/memory/threading-audit.md` 3절) | 처리기는 MainActor 로 추론되어 첫머리에 격리 검사가 있다. 메인 밖에서 불리면 프레임을 받지 못하는 Mac 에서 다른 앱을 스크롤할 때 앱이 죽는다. 노출은 첫 터치 전, 트랙패드만 있는 Mac 으로 좁다 | 사용자가 Mac 을 쓰는 동안 1분 실험, 또는 `FrameReceptionMonitor` 를 바꿀 때 |
| 설정 창 위 터치 충돌(2026-12-13 수정)의 실제 경로 | 손쉬운 사용을 허용한 빌드에서 커서를 설정 창 각 탭 위에 두고 손가락을 대고 뗀다(`system-manual-checks.md` "설정 창 위 터치") | 테스트 호스트는 손쉬운 사용 권한이 없고 런타임을 시작하지 않는다. 테스트 호스트는 사용자 앱과 bundle id 가 같아 AX 를 부르면 사용자의 손쉬운 사용 항목을 건드릴 수 있다. 스크래치 실험에서도 SwiftUI 충돌 자체는 재현하지 못했다(자기 프로세스 요청이 호출 스레드에서 처리되는 것만 확인) | 수정은 자기 프로세스로 가는 AX 요청을 없애는 것이라 같은 경로는 남지 않는다. 남은 위험은 다른 경로의 메인 밖 UI 접근인데 점검에서 찾지 못했다 | v0.1.1 실기 확인 |
| 커서 아래 앱 조회(창 서버 + Finder AX) | 손쉬운 사용 권한을 준 앱에서 로그 수준을 디버그로 두고 Safari·Finder 빈 영역 위에 손가락을 올린다. 기대: `runtime` 범주의 `cursor application com.apple.Safari, excluded ["trackpad.threeSwipeLeft", "trackpad.threeSwipeRight"]`, Finder 빈 영역은 `excluded ["trackpad.oneFixOneSlide"]` | 권한 부여 금지 | 조회 실패 시 전역 바인딩만 적용된다 | 3단계 수동 확인 |
| 핫플러그 | Magic Trackpad 연결·해제 후 `status.devices` 갱신 | 외장 기기 없음 | 알림 뒤 1초 안에 기기가 목록에 안 나타나면 다음 알림까지 빠진다 | 외장 트랙패드가 있을 때 |
| 잠자기·깨우기·세션 전환 | 잠자기 후 깨우고 제스처 동작 확인 | 사용 중인 Mac 을 재울 수 없음 | 깨운 뒤 콜백이 멈추면 재생성이 필요하다(재생성은 구현됨) | 3단계 수동 확인 |
| 로그인 항목 등록 | `/Applications` 에 설치한 서명 앱에서 켜기·끄기·승인 대기 | 사용자 로그인 항목 변경 금지 | 서명·위치 문제는 `lastErrorMessage` 로만 드러난다 | 배포 빌드 확인 때 |
| 설정 화면 URL 두 개 | `openTrackpadSettings()`, `openSystemSettings()` 실행 | 사용자 화면 변경 | URL 이 바뀌었으면 아무 화면도 열리지 않는다 | 3단계 수동 확인 |
| 트랙패드 설정 키가 없을 때의 기본값 | 새 사용자 계정에서 키 유무와 시스템 설정 UI 대조 | 계정 생성 불가 | 기본값 가정이 틀리면 충돌 안내가 빠지거나 더 뜬다 | 필요해질 때 |
| 백업 이동 실패 시 쓰기 차단 | 읽기 전용 디렉터리에 깨진 파일을 두고 `load` → `save` | 권한 조작이 필요한 드문 경우 | 차단이 안 되면 깨진 파일을 덮어쓴다(코드는 차단함) | 필요해질 때 |
| `GestureRuntime.start`·`stop` 전체 경로 | 앱에서 `start(with:)` 후 상태 확인 | 실제 기기·NSWorkspace·권한 조회가 섞여 단위 테스트에 부적합. 기기 시작·중지 경로는 스크래치 실행 파일로 확인함 | 조립 순서 오류는 UI 연결 후에 드러난다 | UI 단계 실행 확인 |
| 실제 이벤트 탭 설치·제거·재활성화 | 권한을 준 서명 빌드에서 `start` 후 권한을 껐다 켠다(`system-manual-checks.md` 의 이벤트 탭 절) | 활성 탭은 사용자 입력 전체를 가로채고, 테스트 호스트는 권한이 없다 | 권한 철회 때 입력이 멈출 위험(플랫폼 노트 b3)은 실기에서만 확인된다 | 3단계 수동 확인 |
| 이벤트 post 전부(키·미디어 키·클릭·스크롤·커서 이동)와 `eventSourceUserData` 가 탭까지 보존되는지 | `system-manual-checks.md` 의 키 합성·미디어 키·합성 이벤트 절 | 사용 중인 Mac 에 입력을 보낼 수 없음 | 표시가 사라지면 합성 클릭이 탭에 다시 잡혀 엔진에 보고된다 | 3단계 수동 확인 |
| AX 창 조작 전부(활성화, 전체 화면, 최소화, 줌, 배치, Finder 창 닫기, Safari 탭, Move/Resize) | `system-manual-checks.md` 의 창 조작·Move/Resize 절 | 다른 앱 창을 움직일 수 없음, 권한 부여 금지 | 앱마다 AX 노출이 달라 일부 앱에서 동작하지 않을 수 있다 | 3단계 수동 확인 |
| `CoreDockSendNotification` 실제 호출과 대체 실행 | Mission Control 등 5개 액션 실행 | 사용자 화면을 바꿈. 심볼 존재만 스크래치에서 확인 | macOS 26 에서 알림 이름이 다르면 아무 일도 없다 | 3단계, macOS 26 실기 |
| 스크립트 실행과 -1743 거부 문구 | 다른 앱을 제어하는 `.scpt` 실행 | 사용자 앱을 제어하게 됨 | 문구가 길면 UI 표시가 잘린다 | 3단계 수동 확인 |
| `CGDisplayHideCursor` 가 백그라운드 앱에서 동작하는지 | 한 손가락 그리기 실행 | 사용자 커서를 숨길 수 없음 | 숨겨지지 않으면 그리는 동안 커서가 보인다(복귀는 동작) | 3단계 수동 확인 |
| 기기 목록 재생성 때 `reset()` | 깨우기·세션 복귀·핫플러그 뒤 `scheduleDeviceRebuild` → `stopDevices` → `pipeline.reset()` → `startDevices` | `start(with:)` 를 거쳐야 해서 단위 테스트에 부적합. 코드 확인만 했다(`GestureRuntime.stopDevices`) | 순서가 바뀌면 사라진 기기의 소유가 남아 다른 기기의 입력이 무시된다 | 런타임 수명 코드를 바꿀 때 |
| 커서 앱 조회와 첫 프레임의 경쟁 | 외장 마우스로 커서를 다른 앱 위로 옮긴 직후(터치 없이) 두 손가락을 가장자리에 동시에 대 Side Scroll | 조회는 터치 시작·끝에만 하고 비동기다. 포인팅 터치의 끝 조회로 트랙패드 사용은 덮었다(`BindingScopePathTests.testApplicationReachedByPointingAppliesFromTheFirstFrameOfTheNextTouch`) | 첫 프레임에 진입을 판정하는 Side Scroll 이 이전 앱의 구성으로 판정된다(앱별 Side Scroll 바인딩이 그 터치에서 동작하지 않거나, All Unassigned 앱에서 자동 스크롤이 시작) | 실기에서 앱별 Side Scroll 누락이 보고되면 |
| AX 호출이 응답 없는 앱에서 MainActor 를 막는 시간 | 멈춘 앱 위에서 창 액션 | 멈춘 앱을 만들 수 없음 | 커서 아래 히트 테스트는 2026-12-13 부터 앱 요소(1초)라 호출마다 1초까지, 한 액션의 여러 호출을 합하면 몇 초까지 막힐 수 있다 | 문제가 보고될 때 |
| 이벤트 탭 설치 조건(권한 + 인식 켜짐 + 트랙패드) | 인식을 끄거나 트랙패드가 없을 때 탭이 제거되고 다시 켜면 설치되는지(`system-manual-checks.md` 이벤트 탭 절) | `GestureRuntime.updateEventTap` 은 `start(with:)` 뒤에만 돌고, `start` 는 실제 기기·권한 조회를 섞어 단위 테스트에 부적합. 코드 확인만 했다 | 조건 판정이 빠진 경로가 있으면 다음 1초 감시까지 탭이 남거나 없다 | 런타임 수명 코드를 바꿀 때 |
| 탭 자신의 권한 감시(utility 큐 타이머) | 탭을 설치한 뒤 권한을 끈다 | 실제 탭 설치가 필요하다(활성 탭은 사용자 입력 전체를 가로챈다) | 타이머가 돌지 않으면 MainActor 가 막힌 동안 제거가 늦어진다(런타임 1초 감시는 그대로 있다) | 3단계 수동 확인 |
| 설치 때 버튼 상태 맞추기 | 탭이 제거된 동안 버튼을 뗀 뒤 다시 설치 | `installEventTap` 은 실제 탭을 만든다. 같은 함수를 쓰는 재활성화 경로는 `EventTapTests` 로 덮었다 | 설치 경로만 깨지면 다음 클릭까지 엔진 눌림 상태가 남는다 | 이벤트 탭 코드를 바꿀 때 |
| 화면 잠금 판별 | 잠금 중 제스처 | 사용 중인 Mac 을 잠글 수 없다. 잠금 해제 상태에서 `CGSSessionScreenIsLocked` 키가 없어 거짓으로 읽히는 것만 스크래치에서 확인했다 | 잠금 중에도 키가 없으면 잠금 중 액션이 그대로 실행된다 | 3단계 수동 확인 |
| 중복 실행 처리(`AppDelegate`) | 두 사본 실행 | 앱 시작 경로이고 다른 앱을 다시 여는 부작용이 있다 | 다시 열기가 reopen 을 보내지 않으면 나중 사본은 아무 창 없이 종료된다(먼저 사본은 그대로 동작) | 3단계 수동 확인 |
