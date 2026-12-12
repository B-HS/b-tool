# PROCESS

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

- [ ] 엔진 1: 인식기 뼈대, One-Fix·Two-Fix 계열, 탭·클릭 판정, 계약 테스트 5개 (opus)
- [ ] 엔진 2: 스와이프, 핀치, 순차 터치, 가장자리 스크롤, 문자 인식 (opus)
- [ ] 엔진 검토: 사양 대조와 오인식 테스트, 수정 (opus)
- [ ] 시스템 1: 멀티터치 브리지, 파이프라인, 런타임, 설정 저장, 권한, 로그인 항목, 수명 (opus)
- [ ] 시스템 2: 이벤트 탭, 액션 실행, 창 조작 (opus)
- [ ] UI: 앱 모델, 메뉴 막대, 설정 화면, 오버레이, 한·영·일 문자열 (opus)
- [ ] 배포: CI·Release 워크플로, 버전 검사 스크립트, 아이콘, README, RELEASE 문서 (sonnet)
- [ ] 2단계 검증과 커밋 (메인)

### 3단계 통합과 검증

- [ ] 엔진·시스템·UI 연결 (opus)
- [ ] 리뷰: 제스처 사양 대조, 동시성·시스템 안전성, UX·문서 (opus)
- [ ] 수정과 최종 검증: Debug·Release 빌드, 테스트, 버전 검사 (opus·sonnet)
- [ ] 3단계 커밋 (메인)

### 사용자 확인 대기

- [ ] GitHub 저장소 생성과 push — 외부 공개 작업이라 확인 후 진행
- [ ] 저장소 시크릿 등록: `MACOS_CERTIFICATE`, `MACOS_CERTIFICATE_PASSWORD`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD` — 값은 사용자만 입력할 수 있다
- [ ] 실제 트랙패드에서 제스처 수동 확인 — 손쉬운 사용 권한 부여가 필요하다
