# 시스템 실기 확인 목록

작성일 2026-12-12. 자동 테스트로 확인할 수 없는 시스템 1·2 동작이다. 실제 이벤트 post, AX 쓰기, Dock 알림, 이벤트 탭이 필요하므로 손쉬운 사용 권한을 준 서명 빌드에서, 사용자가 직접 트랙패드를 쓰며 확인한다. 설계는 `docs/memory/system-design.md`.

준비
- 고정 서명(Apple Development 또는 Developer ID)으로 빌드해 `/Applications` 에 두고 실행한다. ad-hoc 서명은 빌드마다 권한을 다시 줘야 한다.
- 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용에서 FourGesture 를 켠다.
- 로그 보기: `log stream --predicate 'subsystem == "com.bhs.fourgesture"' --level debug`, 앱 설정의 로그 수준은 디버그.
- 3단계 통합(실제 인식기 연결) 뒤에 한다. 대역 인식기에서는 제스처 이벤트가 나오지 않는다.

## 이벤트 탭과 권한

- [ ] 권한을 준 뒤 1초 안에 탭이 설치된다. 기대: `event tap installed` 로그, `status.isEventTapActive == true`.
- [ ] 실행 중 손쉬운 사용 권한을 끄면 1초 안에 탭이 제거되고 키보드·마우스가 멈추지 않는다. 기대: `event tap removed` 로그, 입력 정상. 멈추면 플랫폼 노트 b3 의 위험이 실재하는 것이므로 즉시 보고한다(설정 UI 의 "권한을 끄기 전에 종료" 안내가 필요).
- [ ] 권한이 없을 때 Three-Finger Tap(기본 Middle Click)을 하면 실패 안내가 보인다. 기대: "손쉬운 사용 권한이 없어 제스처 동작을 실행하지 못했습니다."
- [ ] 평소 클릭·드래그·오른쪽 클릭·스크롤이 지연 없이 동작한다. 기대: 체감 지연 없음, `re-enabled after timeout` 로그 없음.
- [ ] 보안 입력(암호 입력란) 중에도 탭이 유지되거나 다시 켜진다. 기대: `re-enabled after user input` 로그 뒤 정상 동작.

## 클릭 변환과 억제

- [ ] Three-Finger Click 을 Middle Click 에 묶고 Safari 링크를 세 손가락으로 클릭한다. 기대: 새 탭(가운데 클릭)으로 열림, 원래 왼쪽 클릭은 일어나지 않음.
- [ ] 같은 상태에서 세 손가락으로 누른 채 드래그한다. 기대: 가운데 버튼 드래그로 전달, 드래그 중 페이지가 스크롤되지 않음.
- [ ] Four-Finger Click 을 Open Link in New Tab 에 묶고 링크를 네 손가락으로 클릭한다. 기대: Cmd+클릭과 같은 결과(새 탭).
- [ ] Four-Finger Click 을 Mission Control 에 묶는다. 기대: 클릭은 먹히고 Mission Control 이 열림.
- [ ] One-Fix 탭(검지 고정 + 중지 탭) 중 탭하여 클릭이 일어나지 않는다. 기대: 클릭 없이 Previous/Next Tab 만.
- [ ] Move/Resize 모드 중 트랙패드를 클릭한다. 기대: 클릭은 먹히고 모드 종료.

## 합성 이벤트 표시

- [ ] Left/Right/Middle Click 액션이 FourGesture 자신의 탭에 다시 잡히지 않는다. 기대: 액션 뒤 `buttonDown` 관련 동작 없음, 클릭이 한 번만 일어남.
- [ ] 자동 스크롤 중 합성 스크롤이 억제되지 않는다. 기대: 끊김 없이 스크롤.

## 키 합성과 앱별 예외

- [ ] Next/Previous Tab(Ctrl+Tab, Ctrl+Shift+Tab)이 Safari·Chrome 에서 동작한다.
- [ ] Close Tab 은 커서 아래 창을 앞으로 가져온 뒤 그 창의 탭을 닫는다. 기대: 다른 창이 앞에 있어도 커서 아래 창의 탭이 닫힘. 다른 앱의 창이면 그 앱이 활성화되며 키가 그 앱에 감(활성화 직후 키가 이전 앱으로 가면 보고).
- [ ] Quit 이 Finder 에서는 Finder 창만 모두 닫고 Finder 는 종료하지 않는다. 다른 앱은 Cmd+Q 로 종료된다.
- [ ] Refresh: Safari 새로 고침, Mail 은 새 메일 받기(Shift+Cmd+N), Preview·Messages 는 아무 일도 없음.
- [ ] Open Recently Closed Tab: Safari 는 Cmd+Z 로 닫은 탭 복구, Chrome 은 Shift+Cmd+T.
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
- [ ] 응답 없는 앱 위에서 창 액션을 해도 FourGesture 메뉴가 1~6초 이상 멈추지 않는다(시스템 전체 요소의 히트 테스트는 기본 시간 제한 6초).

## Move / Resize

- [ ] One-Fix One-Slide 아래로 → 커서 아래 창이 앞으로 오고 표시기가 뜨며 창이 커서를 따라 움직인다.
- [ ] 위로 → 크기 조절. 커서를 창 왼쪽·위쪽 가장자리 밖으로 밀면 커서가 가장자리 3pt 안에 머문다.
- [ ] 최소 크기가 있는 앱에서 더 줄이려 해도 창이 튀지 않고 다시 키울 때 바로 반응한다.
- [ ] 두 손가락 탭으로 이동·크기 조절이 바뀌고 표시기 아이콘이 바뀐다.
- [ ] 전체 화면 창이나 위치를 못 바꾸는 창(Chrome 일부 상태)에서 진입하면 곧바로 취소되고 표시기가 남지 않는다.
- [ ] 바탕화면(창 없음)에서 진입하면 곧바로 취소된다.
- [ ] 커서를 다른 모니터로 옮겨도 표시기가 커서를 따라간다(AppKit 좌표 변환).

## 자동 스크롤과 그리기 커서

- [ ] Right-Side Scroll 을 Auto Scroll 에 묶고 오른쪽 가장자리에서 두 손가락을 위로 민다. 기대: 콘텐츠가 위쪽으로 스크롤, 멀리 밀수록 빨라짐, 손을 떼면 멈춤.
- [ ] 자동 스크롤 중 반대 방향 관성 스크롤이 끼어들지 않는다.
- [ ] 한 손가락 그리기를 켜고 그린다. 기대: 그리는 동안 커서가 숨겨짐(백그라운드 앱의 `CGDisplayHideCursor` 가 무시되면 커서가 보임 → 보고), 끝나면 시작 위치로 커서가 돌아옴, 커서가 계속 숨겨진 채 남지 않음.

## 스크립트와 열기

- [ ] Open File 로 `.txt`, 폴더, `.app` 이 기본 앱으로 열린다. 없는 경로는 "파일을 찾을 수 없습니다" 안내.
- [ ] 자기 자신만 쓰는 `.scpt`(예: `display notification`)가 실행된다.
- [ ] Finder 를 제어하는 `.scpt` 는 거부되고(-1743 예상) "스크립트를 실행하지 못했습니다: 이름 (오류)" 안내가 보인다.
- [ ] Open Website 가 기본 브라우저로 열린다. Launch Browser 가 기본 브라우저를, Launch Finder 가 Finder 를 연다.
- [ ] 설치되지 않은 앱을 실행하는 바인딩은 "앱을 찾을 수 없습니다: 이름" 안내.

## Press 제스처

- [ ] One-Fix-Press Two-Slide-Down(Quit): 트랙패드를 누른 채 두 손가락을 내리면 앱이 종료되고, 손을 뗀 뒤 다른 앱에서 버튼이 눌린 상태로 남지 않는다(드래그가 이어지지 않음).
