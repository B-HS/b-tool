# PROCESS

## 작업: v0.2.1 권한 표시와 줄맞춤 수정, 예전 앱 정리 (2027-01-01)

사용자 지적: 시스템 설정에서 켰는데 "허용 안 됨" 이고, 사이드바의 버전 줄은 필요 없으며 높이도 맞지 않는다. 이어서 이 Mac 에서 중복되는 것을 지우라고 했다. 지적은 `docs/feedback/2027-01-01-small-ui-details.md`, 원인은 `docs/bug/permission-stays-not-allowed-2027-01-01.md` 에 있다.

- [x] 원인 확인 — 설치본이 아니라 개발 빌드가 켜져 있었다
- [x] Debug 빌드의 번들 ID 와 이름 분리, 권한 화면의 버튼을 하나로 줄이고 "다시 등록" 추가
- [x] 사이드바의 버전 줄 삭제, 좌우 가로선을 36 단위로 맞춤(12개 화면을 픽셀로 잼), 한 줄 행 40 · 설명 있는 행 46 으로 통일
- [x] 예전 앱 6개와 개발 폴더의 빌드 복사본을 휴지통으로 옮기고 로그인 항목 4개 삭제. 소스 레포와 예전 설정 파일은 그대로
- [x] v0.2.1 릴리스와 이 Mac 에 설치. 권한이 있는 상태에서 텍스트 편집기 창의 배치 · 복원과 창 전환 화면을 확인
- [x] 창 전환 미리보기의 검은 여백 수정. 모든 창을 칸 크기로 찍던 것을 창 비율로 바꿈(실제 창 5개로 전후 비교)
- [x] 공개 전 점검. 전체 이력에 비밀값 없음, Actions 로그에 개인 정보 없음, 외부 PR 이 시크릿을 쓰지 못하는 구성
- [x] MIT 라이선스 추가, libASPL 라이선스를 앱에 넣음, 비상 해제를 사용자가 정할 때만 있게 변경
- [x] 레포를 공개로 전환(로그인 없이 레포와 다운로드가 열림). v0.2.2 draft 를 만들어 체크섬 · 서명 · 공증을 확인하고 이 Mac 에 설치했다. 권한이 유지되고 이벤트 탭 2개가 켜져 있다. 게시는 사용자가 한다

## 작업: 일곱 앱을 b-tool 하나로 통합 (2027-01-01)

사용자 지시: usager, four-gesture, on-going-lock, whereismycursor, indou, vslight, rotator 를 `b-tool` 하나로 합친다. Sharpening 을 쓰고 자잘한 UI/UX 까지 신경 쓴다. 최소 버전은 macOS 26 으로 통일한다. 배포는 이 레포의 workflow 를 쓰고, 레포 이름을 `four-gesture` 에서 `b-tool` 로 바꿔 여기서 합친다. 결정은 `docs/acknowledge/2027-01-01-b-tool-merge.md` 에 있다.

- [x] GitHub 레포 이름을 `b-tool` 로 변경하고 origin 주소 갱신
- [x] 1. 핵심 로직을 로컬 패키지로 옮기고 기존 테스트 통과
- [x] 2. Sharpening Mac 부품과 공용 기반(단축키, 권한, 로그인 항목, 설정 저장)
- [x] 3. 도구 일곱 개 연결
- [x] 3-1. 창 모서리 반경 조절 추가(작업 중 사용자 요청). `NSConvolutionOverride1` · `2` 를 함께 쓰고 함께 지우며, 상태는 저장하지 않고 시스템에서 읽는다. macOS 26.4 미만에서는 키를 쓰지 않는다
- [x] 3-2. 창 배치 단축키 추가(작업 중 사용자 요청). four-gesture 의 창 배치를 18개 동작으로 넓혀 단축키와 제스처에서 함께 쓴다. 기본 단축키는 사용자가 보낸 사진과 같다
- [x] 4. 메뉴 막대 패널과 설정 창
- [x] 5. 예전 앱의 설정 가져오기, 함께 실행 중인 예전 앱 안내
- [x] 6. 한국어 · 영어 · 일본어 문자열
- [x] 7. 화면을 찍어 밝은 화면과 어두운 화면 확인
- [x] 8. CI · 릴리스 workflow, 스크립트, README, 문서
- [x] 9. 커밋, push, CI 통과, v0.2.0 draft 릴리스. 받은 파일의 체크섬 · Developer ID 서명 · 공증과 실행을 확인했다. 게시는 사용자가 한다

합치면서 반드시 처리할 것:

- [x] 화면을 잠근 동안 제스처 · 창 전환 · 단축키가 동작하지 않게 한다. 따로일 때는 서로 몰랐다
- [x] `SecureInputGuard.reset()` 은 다른 앱이 보안 입력을 켜 두면 끝나지 않는다. 자기가 켠 횟수만 끈다
- [x] 화면 회전이 메인 스레드를 최대 10초 막는다. 창 전환의 키보드 탭이 같은 스레드에 있어 입력이 멈춘다
- [x] 마이크 entitlement 가 없어 hardened runtime 배포본에서 앱별 볼륨이 소리를 받지 못한다
- [x] 단축키를 등록하는 동안 모든 도구의 단축키를 멈추고, 도구끼리 같은 단축키를 알려 준다
- [x] vslight 의 최소 버전 27 을 26 으로 낮춘다(`reorderable()` 교체)

결과: 패키지 테스트(GestureKit, ToolCores 94개, usager 자체 시험 121개)와 앱 테스트 227개(화면 캡처와 파일 패널 확인 포함) 통과. 실제 앱으로 확인한 것과 남은 것은 `docs/quality-assurance/b-tool-manual-checks.md` 에 있다.

## 작업: 기본 바인딩 제거와 프리셋 내보내기·가져오기 (2026-12-13)

사용자 지시: "All Application에 preset은 다 삭제해 one 부터 side scroll까지. 사용자가 그냥 처음부터 넣게하는거야. 또한 프리셋을 export / import할수있게해놓고". 해석과 결정은 `docs/acknowledge/2026-12-12-project-defaults.md` 에 있다.

- [x] 구현 (opus) — 기본 바인딩 제거(트랙패드 9개, 문자 12개, `DefaultBindings.swift` 삭제), 제스처·문자 탭의 "기본값 복원…" 을 "모두 지우기…" 로 변경, 빈 상태 안내, `GestureBindingPreset`(형식 표시와 버전 포함 JSON), "프리셋 가져오기…"·"프리셋 내보내기…". 예전 기본 바인딩은 테스트용 표 `jitouchDefaults` 로만 남김
- [x] 리뷰와 수정 (opus) — critical 0, major 0, minor 4. 3건 수정(같은 앱 항목이 중복된 파일에서 보이지 않는 바인딩이 남던 문제와 문서 2건), 1건 보류(가져오기 경고 문구가 웹사이트 열기의 위험을 따로 설명하지 않음)
- [x] 최종 검증 (sonnet) — 버전 검사, actionlint, 패키지 테스트 193개(엔진 164, Core 29), 앱 테스트 193개(캡처 1개 건너뜀), Debug·Release 빌드, 문자열 키 일치(253, Core 8). 메인이 로그의 핵심 줄을 확인함
- [x] 커밋과 push (메인)
- [ ] 실제 앱에서 확인하지 못한 것 — 열기·저장 패널과 확인 대화상자가 실제로 뜨는지, 한 창의 여러 파일 선택기가 서로 막지 않는지, 저장 패널이 `.json` 확장자를 붙이는지. 아래 충돌 수정 작업의 "실제 창에서 프리셋 패널 확인" 에서 앞의 둘은 확인했다. 남은 것은 실제(원격) 저장 패널에서 저장했을 때의 확장자와 실제 열기 패널로 고른 파일의 가져오기 흐름이다(실기 확인, `ui-manual-checks.md`)

## 작업: 설정 창 위에서 트랙패드를 만지면 앱이 죽는 문제 (2026-12-13)

- [x] 발견 — 메인이 `~/Library/Logs/DiagnosticReports` 에서 v0.1.0 (3) 충돌 보고서 3건을 확인했다(19:45:57, 19:46:02, 20:14:30). 사용자가 알린 것이 아니다
- [x] 원인 — `Sources/Core/System/CursorApplicationLocator.swift` 가 전용 큐(`com.bhs.fourgesture.cursor-application`)에서 시스템 전체 요소로 AX 히트 테스트를 한다. 커서가 FourGesture 자신의 설정 창 위에 있으면 이 조회가 같은 프로세스 안에서 호출 스레드로 처리되어, SwiftUI 가 MainActor 격리 클로저를 백그라운드 스레드에서 평가하고 Swift 6 격리 검사(`_swift_task_checkIsolatedSwift` → `dispatch_assert_queue`)가 프로세스를 중단시킨다. 세 보고서 모두 충돌 스레드의 큐가 이 큐이고, 프레임은 `LaunchAtLoginRow.body`, `GeneralSettingsView.body`, `ActionPicker.body` 의 클로저다. 자기 프로세스인지 검사하는 코드는 히트 테스트 뒤에 있어 늦다
- [x] 재현 조건 — 손쉬운 사용 권한이 있고, 커서가 FourGesture 설정 창 위에 있을 때 트랙패드에 손가락을 대거나 뗌. 자동 테스트와 짧은 실행 확인은 터치가 없어 이 경로를 지나지 않았다
- [x] 원인 실험 — 스크래치 실행 파일로 자기 창 위 지점을 백그라운드 큐에서 시스템 전체 요소로 히트 테스트하면 자기 뷰의 `accessibilityHitTest` 가 메인 밖 스레드에서 불림을 확인했다. SwiftUI 충돌 자체는 실험에서 재현하지 못했다(보고서 프레임으로 확정). 권한 없는 상태의 동작은 확인하지 않았다(`docs/bug/settings-window-crash-2026-12-13.md`)
- [x] 수정과 회귀 테스트 (opus) — 커서 아래 앱·창을 창 서버(`NSWindow.windowNumber(at:)` + 창 소유 pid)로 먼저 정하고 자기 프로세스에는 AX 를 묻지 않는다. Finder 빈 영역만 Finder 앱 요소로 조회. 창 액션의 히트 테스트도 같은 방식(시스템 전체 요소 사용 0). 테스트 `CursorApplicationLocatorTests` 7개, `WindowOwnerTests` 1개(실제 오버레이 패널). 실기 확인 항목은 `first-run-checklist.md` 3절, `system-manual-checks.md` "설정 창 위 터치"
- [x] 실제 창에서 프리셋 패널 확인 (opus) — 결함 없음, 앱 코드 변경 없음. 결과와 남은 확인은 `ui-design.md` 2.4·8절, `platform-notes.md` j절
    - [x] 스크래치 실험으로 방법 확인 — 패널 표시 방식, 버튼 누르기, 메뉴·선택기 항목 고르기, 원격·로컬 패널 차이
    - [x] 테스트 호스트의 실제 설정 창으로 확인하는 테스트 — `Tests/App/SettingsWindowPresetPanelTests`(환경 변수 `FOURGESTURE_UI_PANEL_CHECK` 가 있을 때만). 문자·제스처 탭에서 프리셋 가져오기·내보내기, "다른 앱…", 행의 "앱 실행…"·"파일 열기…" 가 차례로 시트로 열리고 닫힘(서로 막지 않음), 형식과 기본 이름, 취소 뒤 선택기 값 복원, 모두 지우기 확인 대화상자(취소·확인). ko·en·ja 통과(각 약 11초), 일부러 가져오기 버튼을 끊으면 실패함을 확인
    - [x] 확인하지 못한 것 — 원격 패널은 `ok(_:)` 가 없어 실제 저장·열기를 못 한다. 저장 확장자는 스크래치 실험(같은 SwiftUI 패널을 로컬 저장 패널로)에서 `.json` 이 붙음을 확인했다. 가져오기 확인 대화상자·실패 알림은 열기 패널을 로컬 패널로 바꾼 임시 테스트로 실제 창에서 한 번 봤지만 불안정하고 iCloud Drive 접근이 있어 저장소 테스트에서 뺐다. 체크박스는 `ui-manual-checks.md` 제스처·문자 탭
    - [x] 세 언어 캡처에서 제스처·문자 탭 아래 버튼 줄 확인 — ko·en·ja 모두 잘리지 않음(빈 상태 포함). 캡처한 빌드가 방금 빌드임을 `build-info.txt` 의 실행 파일 수정 시각으로 확인
    - [x] 문서(ui-design 2.4·8절, platform-notes j절, ui-manual-checks, ui-test-debt)와 검증 명령 5개
- [x] 같은 종류의 결함 점검 (opus) — AX 를 쓰는 곳 6개와 메인 밖 경로 9개를 읽었다. 다른 결함 없음. 목록은 `system-design.md` 2절
- [x] 리뷰 (opus) — 충돌 수정 검토, 같은 종류 결함 점검, 자기 창에 대한 AX 액션, 패널 확인 테스트 검토. critical 0, major 0. minor 1건 수정(커서 조회 큐의 찾은 요소에 AX 시간 제한이 빠져 있었음). 결과와 방법(메인 밖 경로 표, SIL 의 런타임 격리 검사 215곳 분류, AX 대상 표)은 `docs/memory/threading-audit.md`. 실험 근거가 없는 것은 전역 `NSEvent` 모니터 처리기의 호출 스레드 하나(디스어셈블리 근거만, `system-test-debt.md`). 패널 테스트의 약한 단언 1건은 `ui-test-debt.md` 에 남김
- [x] 최종 검증 (sonnet) — 버전 검사, actionlint, 패키지 테스트 193개(엔진 164, Core 29), 앱 테스트 202개(환경 변수가 필요한 캡처·패널 테스트 2개 건너뜀)를 두 번 실행해 같은 결과, Debug·Release 빌드, 금지 구문 0건, 문자열 키 일치. 메인이 로그의 핵심 줄을 확인함
- [x] 커밋과 push (메인)
- [ ] 임시 회피 — v0.1.0 을 쓰는 동안에는 설정 창을 닫고 제스처를 쓴다
- [x] v0.1.1 draft 릴리스 — 사용자 지시("나머지 기능 다 업데이트하면 draft까지 다 잘해놔")
    - [x] `project.yml` 버전 0.1.1 (빌드 2), `docs/release-notes/v0.1.1.md`, README 요구 사항에 Apple Silicon 추가. 커밋 `7ff0e28`, CI run 49122062997 성공(앱 테스트 202개, 실패 0)
    - [x] Release run 49122238011 성공 — v0.1.1 (빌드 5), 공증 `Accepted`, staple 통과
    - [x] 산출물 확인 — draft 에서 ZIP 을 내려받아 확인: SHA256 일치, `codesign --verify --deep --strict` 통과, hardened runtime, `spctl` 결과 `accepted, source=Notarized Developer ID`, `stapler validate` 통과, 버전 0.1.1 (5), 최소 OS 26.0, arm64. 실행 파일에 `WindowOwner` 심볼과 프리셋 형식 문자열이 들어 있음
    - [x] 릴리스 상태 — draft 로 남아 있고 태그 `v0.1.1` 은 아직 없다. 노트 파일과 draft 본문에 SHA256 을 채웠다
    - [ ] 공개 — 사용자가 한다. 공개 전 실기 확인: 설정 창 위에서 트랙패드를 만져도 죽지 않는지, 프리셋 내보내기로 저장한 파일에 `.json` 이 붙고 가져오기로 다시 읽히는지(`docs/quality-assurance/first-run-checklist.md`, `ui-manual-checks.md`)

## 작업: 손쉬운 사용 권한이 "허용 안 됨" 으로 남는 문제 (2026-12-13)

- [x] 증상 — `/Applications/FourGesture.app`(Developer ID 서명, v0.1.0)을 실행하고 시스템 설정에서 FourGesture 를 켰는데 앱은 "허용 안 됨" 을 보인다. 껐다 켜도 같다
- [x] 추정 원인 — 권한 항목이 12-12 개발 중 실행한 ad-hoc 서명 시험 빌드 때 만들어져 그 서명에 묶여 있고, 지금 실행하는 앱은 서명이 달라 일치하지 않는다. `tccd` 로그와 TCC DB 로 직접 확인하지는 못했다(로그에 해당 기록이 없고 DB 는 읽을 권한이 없다)
- [x] 조치 — `tccutil reset Accessibility com.bhs.fourgesture` 로 항목을 초기화했다
- [x] 사용자 확인 — 항목을 새로 만든 뒤 "허용 안 됨" 이 사라졌다고 사용자가 알려 왔다(2026-12-13). 서명에 묶인 예전 항목이 원인이었던 것으로 본다
- 다시 생기지 않게 하려면 — 같은 bundle id 의 ad-hoc 빌드를 `open` 으로 띄우기 전에 권한 항목이 없는 상태라면 그 빌드의 서명으로 항목이 만들어진다. 실기 확인용 빌드는 `./start.sh`(Developer ID 서명)로 연다

## 작업: Release 워크플로 시험 실행 (2026-12-13)

- [x] 첫 CI — run 49078988597 성공. 변수 없이 기본 러너 `xcode-27` 로 실행됨
- [x] 시크릿 등록 확인 — 사용자가 5개를 넣었고 이름 5개가 저장소에 있음
- [x] Release 시험 실행 — run 49095752237 실패. 버전 계산, 버전 검사, 패키지 테스트 164개, Debug 빌드, 앱 테스트까지 통과하고 "Import signing certificate" 에서 멈춤
    - 로그: `base64: stdin: (null): error decoding base64 input stream`, `MACOS_CERTIFICATE is not valid base64`
    - 원인: `MACOS_CERTIFICATE` 값이 base64 로 디코드되지 않는다. 워크플로는 공백을 지운 뒤 디코드하므로 base64 밖의 문자가 섞였거나 값이 잘린 경우다. 이 단계는 vslight 와 같은 코드다
    - 이후 단계(Release 빌드, 서명, 공증, ZIP, draft)는 건너뛰어 나머지 시크릿 4개는 아직 시험되지 않았다. 태그와 릴리스는 만들어지지 않았다
- [x] `MACOS_CERTIFICATE` 다시 넣기 — 사용자가 다시 넣음(10:05 UTC 갱신 확인). base64 디코드는 통과함
- [x] Release 두 번째 실행 — run 49096311722 실패. 같은 단계의 `security import` 에서 멈춤
    - 로그: `SecKeychainItemImport: The user name or passphrase you entered is not correct.`, `Could not import the .p12. Check MACOS_CERTIFICATE_PASSWORD ...`
    - 원인: `MACOS_CERTIFICATE_PASSWORD` 가 지금 넣은 `.p12` 의 내보내기 암호와 맞지 않는다. 이 시크릿은 처음 넣은 값 그대로다(09:59 UTC)
    - 태그와 릴리스는 만들어지지 않았다. 나머지 시크릿 3개(공증용)는 아직 시험되지 않았다
- [x] `MACOS_CERTIFICATE_PASSWORD` 다시 넣기 — 사용자가 로컬 검증(`verify-signing-cert.sh` 2/3·3/3 통과) 뒤 다시 넣음(10:43 UTC 갱신 확인)
- [x] Release 세 번째 실행 — run 49099764611 성공. v0.1.0 (빌드 3). 인증서 가져오기, Release 빌드, 서명, 공증(`"status":"Accepted"`), staple, ZIP, 릴리스 생성 모두 통과. 시크릿 5개가 모두 동작함
- [x] 산출물 확인 — 릴리스에서 ZIP 을 내려받아 확인: SHA256 일치, `codesign --verify --deep --strict` 통과, hardened runtime, `spctl` 결과 `accepted, source=Notarized Developer ID`, `stapler validate` 통과, 버전 0.1.0 (3), 최소 OS 26.0
    - ZIP 의 실행 파일은 arm64 만 들어 있다(`lipo -archs`). 로컬 Release 빌드는 x86_64 와 arm64 를 모두 포함했다. Intel 지원이 필요하면 워크플로의 빌드 설정을 맞춰야 한다
- [x] 릴리스 상태 — 워크플로는 draft 로 만들었고(로그의 `untagged-…` 주소), 25초 뒤인 10:45:45 UTC 에 공개 상태가 되어 태그 `v0.1.0` 이 `3075174` 에 생겼다. 이벤트 기록의 actor 는 `github-actions[bot]` 인데, vslight 에서 사용자가 직접 공개한 v0.1.3 도 같은 값으로 남아 있어 누가 공개했는지는 이 기록으로 구분되지 않는다. 저장소가 비공개라 외부에는 보이지 않는다
- [x] 릴리스 노트 마무리 — `docs/release-notes/v0.1.0.md` 와 공개된 릴리스 본문에 서명 상태와 SHA256 을 채우고 draft 문구와 ad-hoc 안내를 뺐다. 요구 사항에 Apple Silicon 을 더했다

## 작업: 사용자 Mac 에서 Jitouch 제거 (2026-12-13)

사용자가 "Jitouch 관련된 것을 모두 삭제" 하라고 지시했다. 저장소 밖의 작업이다.

- [x] 확인 — `/Library/PreferencePanes/Jitouch.prefPane` 는 이미 없었다(폴더 수정 시각 19:46). 남아 있던 것: 실행 중인 프로세스와 launchd 서비스 `com.jitouch.Jitouch.agent`, `~/Library/LaunchAgents/com.jitouch.Jitouch.plist`, `~/Library/Logs/com.jitouch.Jitouch.log`, `~/Library/Preferences/com.jitouch.Jitouch.plist`, 설치 영수증 `com.jitouch.Jitouch`, 조사 때 받은 소스 사본(세션 스크래치의 `jitouch-src`)
- [x] 처리 — `launchctl bootout` 으로 서비스를 내려 프로세스를 끝냈다. 파일 3개와 소스 사본은 `/usr/bin/trash` 로 휴지통에 옮겼다(영구 삭제 아님). 설정 도메인은 사라졌다
- [x] 검증 — Jitouch 프로세스, launchd 서비스, 이름에 jitouch 가 들어간 파일이 휴지통 밖에 없음
- [x] 설치 영수증 — 사용자가 `sudo pkgutil --forget com.jitouch.Jitouch` 를 실행했다. `pkgutil --pkgs` 와 `/var/db/receipts` 에 남은 것이 없음을 확인했다
- [ ] 사용자가 할 것 — 휴지통 비우기, 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용 목록에 Jitouch 가 남아 있으면 지우기(`tccutil` 은 앱이 없어 bundle id 를 찾지 못했다)
- 남긴 것 — 이 저장소의 `docs/memory/jitouch-trackpad-spec.md` 등 Jitouch 를 언급하는 프로젝트 문서는 지우지 않았다. 휴지통의 `com.jitouch.Jitouch.plist … .plist` 는 예전 제스처 설정이다

## 작업: 로컬 실행 스크립트 `start.sh` (2026-12-13)

- [x] `start.sh` 작성 — 빌드(`build/`), 서명, 실행 중인 사본 종료, 새 빌드 열기, 실행 경로 확인. 옵션 `--release`, `--no-build`, `--adhoc`, `--logs`. 형식은 TAIDE 의 `start.sh` 를 따랐다
- [x] 서명 방식 — 키체인의 Developer ID Application 또는 Apple Development 인증서를 찾아 서명하고 없으면 ad-hoc. ad-hoc 은 빌드마다 서명이 달라져 손쉬운 사용 권한을 매번 다시 줘야 하기 때문이다. `FOURGESTURE_SIGN_IDENTITY` 로 바꿀 수 있다
- [x] 검증 — `shellcheck` 통과. 실제 실행으로 확인: 기본 경로(Debug 빌드, Developer ID 서명, `codesign --verify --deep --strict` 통과, 실행 경로 일치), 실행 중인 사본이 있을 때 교체(pid 가 바뀌고 1개만 남음), `--no-build --logs`(로그 출력, Ctrl+C 뒤 앱 유지). 확인 뒤 앱은 종료했다
- [ ] 실행하지 않은 경로 — `--release`, `--adhoc`, 인증서가 없을 때의 ad-hoc 대체. 같은 빌드·서명 명령을 최종 검증에서 따로 확인했으므로 스크립트로는 다시 돌리지 않았다
- [x] 문서 — README 의 Build 절과 `docs/quality-assurance/first-run-checklist.md` 1절을 `./start.sh` 로 바꿨다

## 작업: FourGesture v0.1.0 초기 구현

Jitouch 의 트랙패드 제스처 기능을 대체하는 macOS 26 이상용 메뉴 막대 앱을 새로 만든다.

진행 방식: 메인 세션은 요구사항 해석·분해·통합·판정·Git 만 맡는다. 조사·구현·검증은 Workflow 에이전트(opus·sonnet)가 수행한다. Agent 도구의 서브에이전트는 쓰지 않는다.

전제와 기본값은 `docs/acknowledge/2026-12-12-project-defaults.md` 에 있다.

### 1단계 조사와 기반

- [x] Jitouch 트랙패드 제스처·액션·설정 사양 조사 — `docs/memory/jitouch-trackpad-spec.md` (sonnet). 트랙패드 제스처 32개, 문자 제스처 39개, 내장 액션 43개. 라이선스 GPL-3.0 확인
- [x] macOS 26/27 플랫폼 검증 — `docs/memory/platform-notes.md`, `docs/utils/probe-multitouch.swift` (opus). 27.2 에서 기기 1개 열거, 콜백 등록·시작 성공. 터치 프레임은 관찰하지 못함(사용자가 외장 포인팅 장치 사용 중)
- [x] 프로젝트 골격과 모듈 계약 — `project.yml`, `Packages/GestureKit`, `docs/memory/architecture.md` (opus)
- [x] 계약 검토와 보완 (opus) — 결함 14건(blocking 1건: 타임스탬프 단조성) 반영. 패키지 테스트 23개, 앱 빌드, 앱 테스트 2개 통과
- [x] 저장소 초기화와 기반 커밋 (메인)

### 2단계 구현

- [x] 엔진 1: 인식기 뼈대, One-Fix·Two-Fix 계열, 탭·클릭 판정, 계약 테스트 (opus) — 엔진 테스트 77개
- [x] 엔진 2: 스와이프, 핀치, 순차 터치, 가장자리 스크롤, 문자 인식 39자 (opus) — 엔진 테스트 140개, 돌연변이 31개 모두 검출
- [x] 엔진 검토: 사양 대조와 오인식 테스트 (opus) — 결함 4건 수정(두 번째 기기 터치 오인식, 오른쪽 클릭 억제, 엄지 필터 떨림 탭, 문서 1건). 엔진 테스트 163개, 프레임당 약 5µs(debug). `docs/memory/engine-review.md`
- [x] 시스템 1: 멀티터치 브리지, 파이프라인, 런타임, 설정 저장, 권한, 로그인 항목, 수명 (opus) — `docs/memory/system-design.md`
- [x] 시스템 2: 이벤트 탭, 액션 실행(내장 43개), 창 조작 (opus) — 앱 테스트 101개
- [x] UI: 앱 모델, 메뉴 막대, 설정 화면 5개 탭, 오버레이, 한·영·일 문자열 236개 (opus) — 앱 테스트 145개. 실제 설정 창을 세 언어로 캡처해 확인. `docs/memory/ui-design.md`
- [x] 배포: CI·Release 워크플로, 버전 검사 스크립트, 아이콘, README, RELEASE 문서 (sonnet) — actionlint 통과, 시크릿·변수 이름이 vslight 와 같음을 diff 로 확인
- [x] 2단계 검토와 커밋 (메인)

2단계에서 메인이 정한 것

- 계약 문구 정정 요청 6건(코드 변경 없음)은 3단계 통합에서 `architecture.md` 와 GestureCore 문서 주석에 반영한다.
- 엔진 검토의 판단 항목(`engine-review.md` 10절): 4번(대기 중 손가락이 0개가 되면 창 이동 대기 모드를 버림)과 7번(세 손가락 스크롤 억제는 연속 스크롤에만)은 반영한다. 3번(엄지+세 손가락 오므리기)은 시스템 충돌 안내에 추가한다. 1·2·5·6번과 그리기 중 스크롤 억제, 커서 숨김 방식은 실기 확인 뒤 정한다.

### 3단계 통합과 검증

- [x] 통합: GestureEngine 링크, 실제 인식기 연결, 계약 문구 6건 반영, 전체 경로 테스트 29개 (opus) — 커서 아래 앱 조회 시점 어긋남 1건 수정. `docs/memory/integration-notes.md`
- [x] 리뷰 3갈래: 시스템 안전성·동시성, 사양 대조·첫 실행 경험, 코드 품질·UI·문자열 (opus) — critical 0, major 3, minor 28
- [x] 리뷰 결과 수정 (opus) — 21건 수정(major 3건 모두: 창 활성화 실패 시 키가 다른 앱으로 가던 문제, 첫 실행에 창이 없던 문제, 아이콘을 숨긴 채 실행하면 UI 가 없던 문제), 2건 기각, 9건 보류. `docs/bug/review-2026-12-12.md`
- [x] 문서 마무리: README, `docs/release-notes/v0.1.0.md`, `docs/quality-assurance/first-run-checklist.md` (sonnet)
- [x] 최종 검증 (sonnet) — 버전 검사, actionlint, 패키지 테스트 164개, 앱 테스트 186개(캡처 테스트 1개 건너뜀), Debug·Release 빌드, ad-hoc 서명 검증, ZIP 패키징, Release 앱 8초 실행 모두 통과. 로그는 세션 스크래치의 `final-verify/` 에 있고 메인이 핵심 줄을 확인했다
- [x] 3단계 커밋 (메인)

보류한 것(이유는 `docs/bug/review-2026-12-12.md` 와 `docs/memory/integration-notes.md`)

- 설정 파일 쓰기 실패를 UI 에 드러내기(계약 변경 필요)
- 제스처 탭 행의 충돌 표시, 메뉴 상태 줄의 권한 버튼, 배치·여백 다듬기
- 창/윈도우 용어 통일과 두 문자열 카탈로그의 표기 관례(사용자 결정 필요)
- Core 와 Features 에 중복된 자판 조회·키 코드 표 정리, `TouchFrameScript` 를 제품 라이브러리에서 분리

### 사용자 확인 대기

- [ ] 실제 트랙패드 확인 — `docs/quality-assurance/first-run-checklist.md` 순서대로. 지금까지 터치 프레임을 한 번도 관찰하지 못해 좌표 방향, 상태 번호, 임계값이 모두 실기 미검증이다
- [x] GitHub 저장소 생성과 push — 2026-12-13 사용자 지시로 `B-HS/four-gesture` 를 비공개로 만들고 `main` 을 push 했다
- [ ] 저장소 시크릿 등록: `MACOS_CERTIFICATE`, `MACOS_CERTIFICATE_PASSWORD`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD` — 값은 사용자만 입력할 수 있다. 없으면 ad-hoc 서명 draft 로 만들어진다
- [ ] 공개 전환 — 실기 확인 뒤 사용자가 정한다. README 의 다운로드 링크는 공개 저장소를 전제로 한다
- [ ] 실기 확인 뒤 결정할 것: `docs/memory/engine-review.md` 10절의 1·2·5·6번, 그리기 중 스크롤 억제, 한 손가락 그리기의 커서 숨김 방식
