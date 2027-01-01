# b-tool 구조

## 폴더

| 위치 | 내용 |
| --- | --- |
| `Sources/App` | 시작, 메뉴 막대 아이콘, 설정 창, 도구를 묶는 `ToolHub` |
| `Sources/Panel` | 메뉴 막대에서 여는 패널 |
| `Sources/Settings` | 설정 창의 화면. 도구마다 파일 하나 |
| `Sources/Design` | Sharpening 을 Mac 의 SwiftUI 로 옮긴 부품. 색은 `Tone`, 치수는 `Metric` |
| `Sources/Shared` | 도구 목록, 단축키, 권한, 언어, 예전 설정 가져오기 |
| `Sources/Tools/<도구>` | 도구의 모델과 시스템 연결 |
| `Packages/GestureKit` | 제스처 인식 |
| `Packages/ToolCores` | AppKit 없이 시험하는 나머지 핵심 로직과 `usager-statusline` 헬퍼 |
| `Driver` | 앱별 볼륨용 오디오 드라이버(libASPL) |

제스처의 내부 구조는 `architecture.md`, `system-design.md`, `engine-design.md` 에 있다.

## 가져온 곳

| 레포 | 커밋 |
| --- | --- |
| `on-going-lock` | `d4249a5` |
| `indou` | `d201eb9` |
| `vslight` | `0285535` |
| `rotator` | `bb5965e` |
| `usager` | `6ae085a` |
| `whereismycursor` | `cd03ccc` |

이력은 옮기지 않았다. 예전 이력은 각 레포에서 본다.

## 도구가 지키는 약속

- 도구는 `start()` 와 `stop()` 을 가진다. 꺼진 도구는 단축키, 이벤트 탭, 타이머, 네트워크를 쓰지 않는다. 설정 화면은 꺼져 있어도 고칠 수 있다.
- 단축키는 `HotkeyCenter` 로만 등록한다. 겹치면 나중에 등록한 쪽에 먼저 쓰는 쪽의 이름을 알린다. 창 전환만 보조키를 떼는 순간을 알아야 해서 자기 이벤트 탭을 쓴다.
- 단축키를 적는 동안(`setRecording`) 모든 단축키와 창 전환을 멈춘다.
- 화면을 잠그면 `ToolHub` 가 제스처, 창 전환, 비상 해제를 뺀 단축키를 모두 멈춘다.
- 메인 스레드를 막지 않는다. 창 전환의 키보드 탭이 메인 런 루프에 있어서, 막으면 시스템 전체의 키 입력이 늦어진다.
- 창 모서리는 켜고 끄는 도구가 아니다. 상태를 저장하지 않고 시스템의 두 키를 읽는다.

## 새 도구를 더할 때

1. `Tool` 에 case 를 더하고 `ToolHub` 의 `start` · `stop` 에 잇는다.
2. `SettingsView` 에 화면을 잇는다. 패널의 행은 저절로 생긴다.
3. 글은 한국어로 쓰고 영어 · 일본어를 채운다(아래).

## 문자열

- 원문이 한국어인 문자열 카탈로그(`Localizable.xcstrings`)이다. 부품의 글 인자는 `LocalizedStringResource` 이고, 이미 번역된 값이나 이름은 `.verbatim(...)` 으로 넘긴다.
- 패키지의 글도 `String(localized:)` 로 쓰면 앱의 카탈로그에서 찾는다.
- `Scripts/check-strings.py` 는 소스의 한글 문자열이 카탈로그에 있는지 본다. CI 가 돌린다.
- 번역을 한꺼번에 더할 때는 `SWIFT_EMIT_LOC_STRINGS=YES` 로 빌드하고 `Scripts/update-strings.py <DerivedData> <번역.json>` 을 쓴다. 쓰지 않는 문자열도 지운다.
- 삼항 연산자의 두 글을 선택적 인자에 바로 넣으면 컴파일러가 뽑지 못한다. 타입을 적은 속성으로 뺀다.

## 서명

- `Scripts/sign-app.sh` 하나를 로컬과 배포가 함께 쓴다. 안쪽(디버그 dylib, 헬퍼, 드라이버)부터 서명하고 앱에만 entitlement 를 준다. `--deep` 은 entitlement 를 안쪽에도 주므로 쓰지 않는다.
- `com.apple.security.device.audio-input` 이 없으면 hardened runtime 에서 앱별 볼륨이 소리를 받지 못한다.

## 화면 확인

`TEST_RUNNER_BTOOL_UI_CAPTURE_DIRECTORY=<폴더>` 로 `ScreenCaptureTests` 를 돌리면 모든 화면을 밝은 화면과 어두운 화면으로 찍는다. `-testLanguage ko|en|ja` 로 언어를 바꾼다.
