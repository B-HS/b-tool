# 프로젝트 전제와 기본값 (2026-12-12)

## 사용자가 지시한 것

- Jitouch 가 macOS 27 부터 사실상 설치되지 않아, 트랙패드 제스처 기능에 집중한 앱을 새로 만든다.
- macOS 26 부터 동작하면 된다.
- 부팅 시 자동 실행 같은 기본 기능을 지원한다.
- Jitouch 가 지원하던 트랙패드 기능을 거의 다 만든다.
- 진행은 Workflow 로 하고, 에이전트 모델은 opus·sonnet 중 메인이 고른다. 메인은 오케스트레이션만 하고 Agent 도구의 서브에이전트는 쓰지 않는다.
- README 는 `TAIDE`, `vslight` 처럼 짧고 간단하게 쓴다.
- 배포는 위 프로젝트들의 GitHub 배포 스크립트를 따르고 환경변수 이름을 그대로 쓴다.

## 메인이 정한 기본값 (사용자 미확인)

사용자가 "시작해봐" 로 착수를 지시했고 참고 프로젝트가 스택을 정해 주므로 묻지 않고 아래로 진행한다. 다르게 원하면 이 문서를 고치고 반영한다.

| 항목 | 기본값 | 근거 |
| --- | --- | --- |
| 앱 이름 | `FourGesture` | 작업 디렉터리 이름 `four-gesture` |
| Bundle ID | `com.bhs.fourgesture` | vslight 의 `com.bhs.vslight` |
| 스택 | Swift 6, SwiftUI, XcodeGen, 메뉴 막대 앱(`LSUIElement`) | vslight 와 동일 |
| 최소 OS | macOS 26.0 | 사용자 지시 |
| 터치 입력 | private `MultitouchSupport.framework` | 원시 터치를 읽는 공개 API 가 없다. Jitouch 도 같은 방식이다 |
| 배포 | Developer ID 서명·공증, GitHub draft release, ZIP | vslight `release.yml` |
| 시크릿·변수 이름 | `MACOS_CERTIFICATE`, `MACOS_CERTIFICATE_PASSWORD`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD`, 변수 `MACOS_RUNNER` | vslight `release.yml`, `docs/RELEASE.md` |
| 버전 정책 | 버전·빌드 번호에 숫자 4 금지, 첫 버전 `0.1.0` (빌드 1) | vslight `docs/VERSIONING.md`, `Scripts/check-version.sh` |
| UI 언어 | 한국어·영어·일본어 | vslight `Localizable.xcstrings` |
| 문서 언어 | `README.md`, `docs/RELEASE.md` 는 영어, 나머지 `docs/` 는 한국어 | vslight |
| 커밋 형식 | Conventional Commits, 한국어 명사형 설명 | vslight 히스토리 |
| 범위 | 트랙패드 제스처만. Magic Mouse 제스처는 제외 | 사용자 지시 |
| Jitouch 코드 | 복사·이식하지 않는다. 제스처 이름과 동작만 사양으로 참고하고 구현은 새로 쓴다 | Jitouch 는 GPL-3.0 으로 알려져 있다. 조사 단계에서 확인한다 |
| LICENSE 파일 | 추가하지 않는다 | vslight 에 없다. 라이선스 선택은 사용자 결정이다 |

## 1단계에서 메인이 정한 것 (사용자 미확인)

조사와 계약 검토에서 올라온 열린 질문에 대한 결정이다. 근거는 `docs/memory/architecture.md` 9절에 있다.

| 항목 | 결정 | 바꾸려면 |
| --- | --- | --- |
| Jitouch 라이선스 | GPL-3.0 으로 확인했다. 코드는 복사하지 않고 동작 사양만 참고한다 | - |
| Dashboard 액션 | 제외한다. macOS 10.15 이후 대상이 없다 | - |
| Launchpad 액션 | macOS 26 이후의 "앱(Apps)" 을 연다 | - |
| 앱별·전역 우선 규칙 | 모든 제스처에 같은 4단계 규칙을 쓴다. Jitouch 는 클릭·모드 제스처에 다른 조회를 쓴다 | 계약 수정 필요 |
| 기본 바인딩 | Jitouch 2.82.1 코드 기본값을 따른다. Three-Finger Tap(가운데 클릭)은 시스템의 "세 손가락 탭으로 찾아보기" 와 겹치므로 충돌 안내를 띄운다 | 설정에서 사용자가 바꿀 수 있다 |
| AppleScript 파일 실행 | 다른 앱을 제어하는 스크립트는 지원하지 않는다. Apple Events entitlement 를 두지 않아 서명 절차가 vslight 와 같다 | entitlement, `NSAppleEventsUsageDescription`, 서명 단계 추가 |
| 설정 파일 호환 | 이 버전이 모르는 제스처·액션 항목은 읽을 때 버리고 다음 저장 때 사라진다 | - |
| 2단계 실행 순서 | 엔진, 시스템 → UI, 배포 세 갈래로 진행한다. 앱 타깃은 한 번에 한 에이전트만 고친다 | - |

## 1단계에서 생긴 부작용

- 플랫폼 검증 중 프로브 앱(`com.bhs.fourgesture.mtprobe`)이 손쉬운 사용 권한 상태를 조회해, 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용 목록에 꺼진 상태의 `MTProbe` 항목이 생겼을 수 있다. 권한은 부여되지 않았다. 목록에서 직접 지우면 된다.

## 실기 확인이 남은 것

- 1단계 동안 사용자가 외장 포인팅 장치를 쓰고 있어 트랙패드 터치 프레임을 한 번도 관찰하지 못했다. 기기 열거, 콜백 등록, 시작은 성공했다. 프레임 수신과 필드 값(좌표 방향, 상태 번호, 시계)은 트랙패드를 만지면서 확인해야 한다.

## 확인이 필요한 결정

- GitHub 저장소 생성(이름, 공개 여부)과 push: 외부 공개 작업이므로 구현이 끝난 뒤 사용자에게 묻는다. 그 전까지는 로컬 커밋만 한다.
- 저장소 시크릿 값 입력: 사용자만 할 수 있다.
