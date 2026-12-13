# 시스템 실기 확인 목록

작성일 2026-12-12. 자동 테스트로 확인할 수 없는 시스템 1·2 동작이다. 실제 이벤트 post, AX 쓰기, Dock 알림, 이벤트 탭이 필요하므로 손쉬운 사용 권한을 준 서명 빌드에서, 사용자가 직접 트랙패드를 쓰며 확인한다. 설계는 `docs/memory/system-design.md`.

준비
- 고정 서명(Apple Development 또는 Developer ID)으로 빌드해 `/Applications` 에 두고 실행한다. ad-hoc 서명은 빌드마다 권한을 다시 줘야 한다.
- 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용에서 FourGesture 를 켠다.
- 로그 보기: `log stream --predicate 'subsystem == "com.bhs.fourgesture"' --level debug`, 앱 설정의 로그 수준은 디버그.
- 앱은 3단계 통합부터 실제 인식기(`TrackpadGestureRecognizer`)를 쓴다. 전체 경로는 합성 프레임으로 자동 테스트했으므로(`docs/memory/integration-notes.md`) 여기서는 실기에서만 드러나는 것을 본다.
- 첫 항목은 프레임 자체다. 아래 "터치 입력" 절이 실패하면 나머지 제스처 항목은 의미가 없다.

## 터치 입력

- [ ] `docs/utils/probe-multitouch.swift` 를 20초 실행하며 손가락 1~3개를 올리고 위·오른쪽으로 민다. 기대: 프레임 수 > 0, x 오른쪽 증가, y 위쪽(사용자에게서 멀어짐) 증가, 0~1 범위, 상태 3→4→5 순서, 마지막에 접촉 없는 프레임 하나. 다르면 `MultitouchRecord.contact(at:)`·`phase(rawState:)` 를 고친다.
- [ ] 앱 설정 일반 탭의 "지금 닿은 손가락" 이 실제 손가락 수와 같다.
- [ ] 마지막 빈 프레임에 기대는 억제(3단계 리뷰): Three-Swipe 하나를 묶고 세 손가락 스와이프 뒤 손을 뗀다. 또는 Side Scroll 뒤 손을 뗀다. 그다음 다른 연속 스크롤 장치(외장 마우스의 부드러운 스크롤 등)로 스크롤한다. 기대: 억제되지 않음. 억제되면 빈 프레임이 빠진 것이므로, 파이프라인이 접촉 프레임 뒤 약 100ms 동안 프레임이 없을 때 빈 프레임을 대신 넣는 방어를 검토한다.
- [ ] 터치 중 기기 목록 재생성(3단계 리뷰): 손가락을 올린 채 Magic Trackpad 연결·해제나 잠자기·깨우기를 한다. 기대: 크래시·교착 없음, 다음 터치 정상. `MTDeviceStop` 이 콜백 스레드를 기다리는 것은 유휴 상태에서만 확인했다.

## 설정 창 위 터치 (2026-12-13 충돌 수정)

v0.1.0 은 커서가 설정 창 위에 있을 때 손가락을 대거나 떼면 죽었다(`docs/bug/settings-window-crash-2026-12-13.md`). 테스트 호스트는 권한이 없고 런타임을 시작하지 않아 이 경로를 재현하지 못한다. 손쉬운 사용이 허용된 빌드에서 확인한다. 로그 수준은 디버그.

- [ ] 일반·제스처·문자·인식·정보 탭마다 커서를 설정 창 안에 두고 손가락을 대고 떼기를 열 번쯤 한다. 기대: 크래시 없음(`ls ~/Library/Logs/DiagnosticReports | grep -i FourGesture` 에 새 보고서 없음), 일반 탭 "지금 닿은 손가락" 이 계속 갱신됨, 설정 창 위에서는 `cursor application` 로그가 나오지 않음(자기 창이면 맥락을 유지한다).
- [ ] 제스처 탭의 동작 선택 팝업 위, 일반 탭의 "로그인 시 열기" 스위치 위에서 같은 확인(충돌 보고서 3건의 프레임이 이 두 곳과 일반 탭이었다).
- [ ] 설정 창 위에서 창 액션(Minimize 등)이나 Close Tab 을 묶은 제스처를 한다. 기대: 아무 일도 없음(설정 창이 내려가거나 닫히지 않고 Cmd+W 가 가지 않음), 로그 수준 자세히에서 `skipped without a window to activate under the cursor`.
- [ ] 설정 창의 시트(단축키 기록, 웹사이트 주소)와 프리셋 열기·저장 패널을 연 채 그 위에서 같은 터치를 한다. 기대: 크래시 없음.
- [ ] 프리셋 열기·저장 패널을 연 채 그 패널 위에서 Minimize 나 Close Tab 을 묶은 제스처를 한다. 패널은 다른 프로세스(`openAndSavePanelService`) 소유라 FourGesture 가 그 서비스에 AX 를 묻는다(`docs/memory/threading-audit.md` 5절). 기대: 크래시 없음, FourGesture 메뉴 막대 메뉴가 1초 넘게 멈추지 않음. 패널이 내려가거나 닫혀도 결함은 아니다(v0.1.0 과 같은 대상).
- [ ] 오버레이가 떠 있을 때 커서 아래 앱: 없는 파일을 여는 바인딩으로 실패 알림(화면 위쪽 가운데, 4초)을 띄우고, 떠 있는 동안 그 아래에 있는 Safari 창 위로 커서를 옮겨 손가락을 대고 뗀다. 기대: `cursor application com.apple.Safari` 로그. 알림 패널 때문에 맥락이 유지되거나 바뀌지 않으면 보고.
- [ ] 메뉴 막대 위(앱 메뉴 자리와 다른 앱 상태 항목 자리)에서 손가락을 대고 뗀다. 기대: 직전 맥락이 다른 앱이었다면 `cursor application unknown` 로그(2026-12-13 부터. v0.1.0 은 최전면 앱이나 상태 항목 앱). 같은 자리에서 Close Tab 을 묶은 제스처를 하면 최전면 앱에 Cmd+W 가 가지 않고 `skipped without a window to activate under the cursor`. FourGesture 자신의 상태 항목 위에서도 해 보고, 크래시가 없고 로그가 `unknown` 이거나 아무것도 없는지(자기 창으로 판정되면 맥락 유지) 본다.

## 이벤트 탭과 권한

- [ ] 권한을 준 뒤 1초 안에 탭이 설치된다. 기대: `event tap installed` 로그, `status.isEventTapActive == true`.
- [ ] 실행 중 손쉬운 사용 권한을 끄면 1초 안에 탭이 제거되고 키보드·마우스가 멈추지 않는다. 기대: `accessibility permission revoked, removing event tap`(탭 자신의 감시) 또는 런타임 감시의 `event tap removed` 로그, 입력 정상. 멈추면 플랫폼 노트 b3 의 위험이 실재하는 것이므로 즉시 보고한다(설정 UI 의 "권한을 끄기 전에 종료" 안내가 필요).
- [ ] 메뉴에서 FourGesture 끄기, 또는 일반 탭에서 트랙패드 제스처 끔(3단계 리뷰). 기대: 1초 안에 `event tap removed`, 일반 탭 "클릭·스크롤 처리: 꺼짐", 클릭·스크롤 정상. 다시 켜면 `event tap installed` 와 "켜짐". 검지·약지 간격 자동 설정 시트를 여는 동안에도 꺼졌다 닫으면 다시 켜진다.
- [ ] 응답 없는 앱 위에서 창 액션을 해 MainActor 가 막힌 동안 권한을 끈다(3단계 리뷰). 기대: MainActor 정지와 무관하게 1초 안에 `accessibility permission revoked, removing event tap`.
- [ ] 탭이 꺼졌다 켜진 뒤 버튼 상태(3단계 리뷰): `re-enabled after …` 로그가 난 직후 One-Fix Two-Slide-Down 이 Press 변형으로 나오지 않는다(일반 탭 "마지막으로 인식한 제스처"). 가운데 클릭 변환 중 탭이 다시 켜져도 대상 앱에서 가운데 버튼이 눌린 채 남지 않는다.
- [ ] 입력 모니터링(3단계 리뷰): 프레임이 막혀 `framesNotReceived` 가 보이면 시스템 설정 > 개인정보 보호 및 보안 > 입력 모니터링 목록에 FourGesture 가 있는지 본다. FourGesture 는 `IOHIDRequestAccess`·`CGRequestListenEventAccess` 를 부르지 않으므로 목록에 없을 수 있다. 없으면 안내 문구를 "+ 로 추가" 로 바꾸거나 요청 버튼을 더한다.
- [ ] 권한이 없을 때 Middle Click 에 묶은 Three-Finger Tap 을 하면 실패 안내가 보인다. 기대: "손쉬운 사용 권한이 없어 제스처 동작을 실행하지 못했습니다."
- [ ] 평소 클릭·드래그·오른쪽 클릭·스크롤이 지연 없이 동작한다. 기대: 체감 지연 없음, `re-enabled after timeout` 로그 없음.
- [ ] 보안 입력(암호 입력란) 중에도 탭이 유지되거나 다시 켜진다. 기대: `re-enabled after user input` 로그 뒤 정상 동작.
- [ ] `event tap re-enabled after user input` 의 원인(3단계 리뷰, 통합 실행에서 한 번 관찰): 로그 순서를 본다. 설치 때마다 `event tap installed` 바로 뒤에 한 번만 나오면 `installEventTap` 의 `tapEnable(false)` 가 만든 무해한 알림이다. 그 밖의 시점(보안 입력 등)에 나오면 따로 조사한다.

## 클릭 변환과 억제

- [ ] Three-Finger Click 을 Middle Click 에 묶고 Safari 링크를 세 손가락으로 클릭한다. 기대: 새 탭(가운데 클릭)으로 열림, 원래 왼쪽 클릭은 일어나지 않음.
- [ ] 같은 상태에서 세 손가락으로 누른 채 드래그한다. 기대: 가운데 버튼 드래그로 전달, 드래그 중 페이지가 스크롤되지 않음.
- [ ] Four-Finger Click 을 Open Link in New Tab 에 묶고 링크를 네 손가락으로 클릭한다. 기대: Cmd+클릭과 같은 결과(새 탭).
- [ ] Four-Finger Click 을 Mission Control 에 묶는다. 기대: 클릭은 먹히고 Mission Control 이 열림.
- [ ] One-Fix 탭(검지 고정 + 중지 탭) 중 탭하여 클릭이 일어나지 않는다. 기대: 클릭 없이 Previous/Next Tab 만.
- [ ] Move/Resize 모드 중 트랙패드를 클릭한다. 기대: 클릭은 먹히고 모드 종료.
- [ ] 세 손가락을 트랙패드에 올린 채(Three-Swipe 하나를 바인딩) 외장 마우스 휠을 굴린다. 기대: 휠 스크롤은 통과. 트랙패드의 연속 스크롤만 억제된다.

## 합성 이벤트 표시

- [ ] Left/Right/Middle Click 액션이 FourGesture 자신의 탭에 다시 잡히지 않는다. 기대: 액션 뒤 `buttonDown` 관련 동작 없음, 클릭이 한 번만 일어남.
- [ ] 자동 스크롤 중 합성 스크롤이 억제되지 않는다. 기대: 끊김 없이 스크롤.

## 키 합성과 앱별 예외

- [ ] Next/Previous Tab(Ctrl+Tab, Ctrl+Shift+Tab)이 Safari·Chrome 에서 동작한다.
- [ ] Close Tab 은 커서 아래 창을 앞으로 가져온 뒤 그 창의 탭을 닫는다. 기대: 다른 창이 앞에 있어도 커서 아래 창의 탭이 닫힘. 다른 앱의 창이면 그 앱이 활성화되며 키가 그 앱에 감(활성화 직후 키가 이전 앱으로 가면 보고).
- [ ] 활성화 실패 시 키를 보내지 않는다(3단계 리뷰). One-Fix Two-Slide-Down 에 눈에 보이는 무해한 사용자 단축키를 묶는다(Quit 은 쓰지 않는다). Dock, 메뉴 막대 상태 항목, 바탕화면, 멈춘 앱 위에서 각각 실행한다. 기대: 최전면 앱이 키를 받지 않음, 로그 수준 자세히에서 `skipped without a window to activate under the cursor`. 위 요소들이 정말 AX 창을 내주지 않는지도 함께 본다. 최전면 앱의 창 안이지만 AX 창을 내주지 않는 요소 위에서는 키가 그 앱에 간다.
- [ ] Press 제스처 뒤 버튼 상태(3단계 리뷰): One-Fix-Press Two-Slide-Down 과 One-Fix Two-Slide-Down 에 서로 다른 무해한 액션을 묶는다. Press 제스처 → 손 떼기 → 클릭 없이 일반 Two-Slide-Down 순서로 한다. 기대: 일반 액션. Press 액션이 나오면 합성 왼쪽 버튼 업 때문에 물리 up 이 탭에 오지 않은 것이다(엔진 눌림 상태가 남아 Two-Slide-Down 이 Press 변형으로 바뀐다. 예전 기본 바인딩처럼 Close Tab 과 Quit 을 묶었다면 Close Tab 이 Quit 이 된다).
- [ ] 사용자가 누른 수정 키(3단계 리뷰): Shift 나 Command 를 물리적으로 누른 채 Close Tab, Next Tab 제스처를 한다. 기대: 합성 단축키에 누른 수정 키가 섞이지 않음, 합성 수정 키 up 뒤에도 아직 누르고 있는 수정 키가 다음 클릭에 그대로 실림.
- [ ] Quit 이 Finder 에서는 Finder 창만 모두 닫고 Finder 는 종료하지 않는다. 다른 앱은 Cmd+Q 로 종료된다.
- [ ] Refresh: Safari 새로 고침, Mail 은 새 메일 받기(Shift+Cmd+N), Preview·Messages 는 아무 일도 없음.
- [ ] Open Recently Closed Tab: Safari 는 Cmd+Z 로 닫은 탭 복구, Chrome 은 Shift+Cmd+T. 커서는 뒤쪽 Safari 창 위에, 최전면은 텍스트 편집기일 때 편집기가 Shift+Cmd+T 를 받고 실행 취소가 일어나지 않는다(예외는 키를 받는 최전면 앱 기준, 3단계 리뷰).
- [ ] Scroll to Top/Bottom: Safari 에서 Home/End. 설정을 Cmd+화살표로 바꾸면 Cmd+Up/Down. Word 는 Cmd+Home/End.
- [ ] 자판 배열: Dvorak(또는 프랑스어 AZERTY)으로 바꾼 뒤 Close Tab 이 Cmd+W 로 동작한다(Dvorak 에서 ","자리 키가 눌린 것처럼 동작하면 실패).
- [ ] 한글 입력 상태에서 Copy/Paste 문자 제스처가 Cmd+C/V 로 동작한다.
- [ ] 수정 키가 눌린 채 남지 않는다. 기대: 액션 뒤 일반 타이핑에 Shift·Command 가 섞이지 않음.
- [ ] 사용자 단축키(Function 포함, 예: F11)가 동작하고 Globe 키 동작(이모지·입력 소스 전환)이 일어나지 않는다.

## 미디어 키

- [ ] Play/Pause 가 Music·Safari 영상을 재생·정지한다.
- [ ] Next/Previous(`NX_KEYTYPE_FAST`·`REWIND`)가 다음·이전 곡으로 간다. 기대: 빨리 감기가 아니라 곡 이동. 다르면 `NEXT`(17)·`PREVIOUS`(18)로 바꾼다.
- [ ] Volume Up/Down 이 시스템 음량과 화면 표시를 바꾼다.
- [ ] Brightness Up/Down 이 내장 화면 밝기를 바꾼다(Apple Silicon 에서 합성 키로 동작하는지 미확인).

## Dock 알림과 시스템 기능

- [ ] Mission Control, Application Windows, Show Desktop, Launchpad(앱) 가 열린다. 기대: `CoreDockSendNotification` 경로, `using fallbacks` 로그 없음.
- [ ] Application Switcher(`com.apple.appswitcher.awake`)가 앱 전환기를 띄운다. 안 되면 대체 경로가 없으므로 실패 안내가 보인다.
- [ ] macOS 26 실기에서 위 알림 이름과 `/System/Applications/Apps.app` 이 그대로인지 확인한다.

## 창 조작 (AX)

- [ ] Full Screen 이 Safari·Finder·Terminal 창에서 전체 화면을 켜고 끈다. AX 로 안 되는 앱은 키 대체 경로(Ctrl+Cmd+F, Terminal 은 Opt+Cmd+F)가 동작하는지 본다.
- [ ] Minimize 가 커서 아래 창을 Dock 으로 내린다.
- [ ] Zoom 이 줌(녹색) 버튼 동작을 한다. 기대: 창 확대·복귀. 전체 화면으로 들어가면 보고(macOS 의 녹색 버튼 기본 동작과 AXPress 의 관계 미확인).
- [ ] Maximize / Left / Right 가 커서 화면의 메뉴 막대·Dock 을 뺀 영역을 채운다. 보조 모니터(위·왼쪽 배치 포함)에서도 위치가 맞는다.
- [ ] Un-Maximize 가 첫 Maximize 전의 크기·위치로 돌아간다. Maximize → Left → Un-Maximize 도 첫 원본으로 간다. Maximize 뒤 창을 손으로 옮기면 Un-Maximize 는 아무것도 하지 않는다.
- [ ] Select Tab Above Cursor: Safari 에서 탭 막대 아래 어디서든 커서 x 에 있는 탭이 선택된다. 이미 선택된 탭이면 아무 일도 없다(Safari 26 의 AX 구조 미확인).
- [ ] 응답 없는 앱 위에서 창 액션을 해도 FourGesture 메뉴가 몇 초씩 멈추지 않는다. 커서 아래 히트 테스트는 2026-12-13 부터 그 앱의 앱 요소(시간 제한 1초)로 하므로 AX 호출 하나가 1초를 넘지 않아야 한다. 한 액션에 AX 호출이 여러 번이라 합은 몇 초가 될 수 있다.

## Move / Resize

- [ ] One-Fix One-Slide 아래로 → 커서 아래 창이 앞으로 오고 표시기가 뜨며 창이 커서를 따라 움직인다.
- [ ] 위로 → 크기 조절. 커서를 창 왼쪽·위쪽 가장자리 밖으로 밀면 커서가 가장자리 3pt 안에 머문다.
- [ ] 최소 크기가 있는 앱에서 더 줄이려 해도 창이 튀지 않고 다시 키울 때 바로 반응한다.
- [ ] 두 손가락 탭으로 이동·크기 조절이 바뀌고 표시기 아이콘이 바뀐다.
- [ ] 전체 화면 창이나 위치를 못 바꾸는 창(Chrome 일부 상태)에서 진입하면 곧바로 취소되고 표시기가 남지 않는다.
- [ ] 바탕화면(창 없음)에서 진입하면 곧바로 취소된다.
- [ ] 커서를 다른 모니터로 옮겨도 표시기가 커서를 따라간다(AppKit 좌표 변환).
- [ ] 진입 슬라이드 뒤 두 손가락을 동시에 뗀다. 기대: 모드에 들어가지 않고(표시기 없음), 다음 터치의 포인팅·탭이 평소처럼 동작한다.

## 자동 스크롤과 그리기 커서

- [ ] Right-Side Scroll 을 Auto Scroll 에 묶고 오른쪽 가장자리에서 두 손가락을 위로 민다. 기대: 콘텐츠가 위쪽으로 스크롤, 멀리 밀수록 빨라짐, 손을 떼면 멈춤.
- [ ] 자동 스크롤 중 반대 방향 관성 스크롤이 끼어들지 않는다.
- [ ] 앱 하나에만 Left-Side Scroll 을 Auto Scroll 로 묶고, 다른 앱 위에서 한 손가락으로 커서를 그 앱 위로 옮긴 뒤 곧바로 왼쪽 가장자리에 두 손가락을 동시에 댄다. 기대: 자동 스크롤 시작. 외장 마우스로 옮긴 직후에는 첫 터치가 이전 앱 기준일 수 있다(`system-test-debt.md`).
- [ ] 한 손가락 그리기를 켜고 그린다. 기대: 그리는 동안 커서가 숨겨짐(백그라운드 앱의 `CGDisplayHideCursor` 가 무시되면 커서가 보임 → 보고), 끝나면 시작 위치로 커서가 돌아옴, 커서가 계속 숨겨진 채 남지 않음.

## 스크립트와 열기

- [ ] Open File 로 `.txt`, 폴더, `.app` 이 기본 앱으로 열린다. 없는 경로는 "파일을 찾을 수 없습니다" 안내.
- [ ] 자기 자신만 쓰는 `.scpt`(예: `display notification`)가 실행된다.
- [ ] Finder 를 제어하는 `.scpt` 는 거부되고(-1743 예상) "스크립트를 실행하지 못했습니다: 이름 (오류)" 안내가 보인다.
- [ ] Open Website 가 기본 브라우저로 열린다. Launch Browser 가 기본 브라우저를, Launch Finder 가 Finder 를 연다.
- [ ] 설치되지 않은 앱을 실행하는 바인딩은 "앱을 찾을 수 없습니다: 이름" 안내.

## Press 제스처

- [ ] One-Fix-Press Two-Slide-Down(Quit): 트랙패드를 누른 채 두 손가락을 내리면 앱이 종료되고, 손을 뗀 뒤 다른 앱에서 버튼이 눌린 상태로 남지 않는다(드래그가 이어지지 않음).

## 잠금과 중복 실행 (3단계 리뷰)

- [ ] 화면 잠금 중 액션: Launch Finder 같은 눈에 보이는 액션을 묶고 화면을 잠근 채 트랙패드 제스처를 한다. 기대: 해제 뒤 아무 액션도 실행되지 않았고, 로그 수준 자세히에서 `skipped while the screen is locked`. 이 로그가 나오면 `CGSSessionScreenIsLocked` 가 잠금 중 참으로 읽힌 것이다. 잠금 중 프레임이 오는지(일반 탭 "마지막으로 인식한 제스처"), 잠금 때 `sessionDidResignActive` 가 오는지도 함께 본다.
- [ ] 두 사본: `/Applications` 사본이 실행 중일 때 다른 경로의 사본(Debug 빌드)을 Finder 로 연다. 기대: 나중 사본은 곧 종료되고 먼저 사본의 설정 창이 열림, `pgrep -fl FourGesture` 로 프로세스 하나, 액션이 한 번만 실행됨.

## 시스템 제스처 충돌 (3단계 리뷰)

- [ ] 3손가락 드래그(손쉬운 사용 > 포인터 제어 > 트랙패드 옵션)를 켜고, 로그 수준 디버그로 텍스트 편집기에서 본다. 결과는 일반 탭 "마지막으로 인식한 제스처"와 로그로 확인한다. (a) One-Fix Two-Slide-Down 이 시스템 드래그의 마우스 다운 때문에 One-Fix-Press Two-Slide-Down 으로 바뀌는지(두 제스처에 서로 다른 무해한 동작을 묶어 확인한다). (b) Three-Finger Click 을 Middle Click 에 묶은 상태의 3손가락 드래그가 가운데 버튼 드래그로 바뀌는지. (c) Two-Fix One-Slide 와 Three-Finger Pinch 중에 드래그가 시작되는지. 충돌 목록에는 이 제스처들이 이미 나온다. (a)가 맞으면 엔진에서 시스템 드래그의 다운을 거르는 방법(`engine-review.md` 10절 6번)을 정한다.
- [ ] Mission Control 을 켜고 앱 Exposé 를 끈 상태에서 `TrackpadThreeFingerVertSwipeGesture` 가 0 이 아닌지 `defaults read`(읽기 전용)로 본다. 0 이 아니면 Three-Swipe-Down 이 실제로는 겹치지 않는데도 충돌로 보인다. 앱(Launchpad)·데스크탑 보기 제스처를 시스템 설정에서 끌 때 트랙패드 키(`TrackpadFourFingerPinchGesture`, `TrackpadFiveFingerPinchGesture`)가 바뀌는지, `com.apple.dock` 의 `showLaunchpadGestureEnabled`·`showDesktopGestureEnabled`·`showAppExposeGestureEnabled`·`showMissionControlGestureEnabled` 만 바뀌는지 대조한다. dock 키만 바뀐다면 끈 뒤에도 충돌 안내가 사라지지 않는다.

## 배포 빌드 (3단계 리뷰)

- [ ] ad-hoc 서명 릴리스 ZIP 을 다른 Mac(macOS 26)에서 처음 열 때 시스템 설정 > 개인정보 보호 및 보안의 "그래도 열기" 경로만 통하는지 본다(README 안내와 대조).
- [ ] ad-hoc 새 빌드로 교체한 뒤 손쉬운 사용 목록의 기존 항목이 켜져 있어도 `AXIsProcessTrusted` 가 거짓인지(일반 탭 "허용 안 됨") 본다. 그렇다면 목록에서 지웠다가 다시 추가해야 한다(README 안내와 대조).
