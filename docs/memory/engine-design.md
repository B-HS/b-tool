# GestureEngine 인식기 설계

작성일 2026-12-12. 2단계 엔진 1(뼈대, One-Fix·Two-Fix·N 손가락 탭과 클릭)과 엔진 2(스와이프, 핀치, 순차 터치, 가장자리 스크롤, 문자 인식)의 결과다. 같은 날 검토에서 고친 내용(장치 무시, 왼쪽 버튼 클릭 억제, 실제 착지·떼기 조건)과 3단계 통합에서 메인이 정한 동작 변경 2건(대기 중 손가락 0개면 창 이동 대기 모드 버림, 세 손가락 스크롤 억제는 연속 스크롤만)을 반영했다. 사양 대조표와 검토 기록은 `docs/memory/engine-review.md` 에 있다. 근거 문서는 `docs/memory/architecture.md`(이하 계약)와 `docs/memory/jitouch-trackpad-spec.md`(이하 사양)다. 3단계 통합 담당은 11절을 먼저 읽는다.

## 1. 범위

- 구현함: 공통 전처리와 필터(사양 2절), 트랙패드 제스처 32개 전부(3절), Move / Resize 모드(5.1), 자동 스크롤(3.6, 5절), 클릭 억제(4절), `assessScroll` 억제 판정(계약 2.4), 문자 제스처 39개와 두 손가락·한 손가락 그리기, 힌트, 취소(6절), 시간 판정, 구성 변경, `reset`, `cancelWindowManipulation`, 계약 2.7 의 필수 테스트 1~5번.
- 하지 않음: 실기 튜닝(실기 프레임이 아직 없다). Jitouch 의 점수 기반 그리기 취소(후보 점수 -5 미만)는 같은 방식으로 만들지 않았다. 대신 확정 때 일치 거리가 문턱을 넘으면 `.ended(nil)` 이다(9.3절).

## 2. 파일 구조 (`Packages/GestureKit/Sources/GestureEngine`)

| 파일 | 내용 |
| --- | --- |
| `TrackpadGestureRecognizer.swift` | 유일한 신규 공개 타입. 호출 진입점, 기한 정산, 터치 세션, 모드·자동 스크롤·그리기 위임, 계열 간 중재(우선순위) |
| `GestureFamilies.swift` | `RecognitionContext`(프레임 하나의 판정 입력, 실제 착지·떼기 판정 `hasLandedFinger`·`hasLiftedFinger`, 왼손 물리 방향 `physicalTravel`), `GestureFamilies`(이산 계열 상태 묶음. 통째로 새로 만들어 초기화한다) |
| `TouchPreprocessor.swift` | 장치 소유, 접촉 필터, 왼손 반전, 손가락 추적(`TrackedFinger`), 엄지·손바닥 필터, `PreparedFrame`(필터 후 손가락, 필터 전 손가락, 표면 크기) |
| `GestureThresholds.swift` | 제스처 임계값. 고정값은 `static`, 설정에서 나오는 값은 인스턴스(`init(parameters:)`) |
| `SurfaceGeometry.swift` | `SurfaceVector`, `TouchPoint` 의 거리·평균·대각 순위(x+y)·좌우 반전 |
| `OneFixTapRecognizer.swift` | One-Fix Left/Right-Tap, 탭 대기 중 클릭 억제 판정 |
| `OneFixSlideDetector.swift` | One-Fix One-Slide 동작 판정. 모드 진입과 모드 종료 두 곳에서 쓴다 |
| `WindowManipulationSession.swift` | Move / Resize 모드: 시작 대기(손가락이 0개가 되면 조용히 버림), `.began`, 전환 탭, 종료 탭, 종료 슬라이드 |
| `OneFixTwoSlideRecognizer.swift` | One-Fix(-Press) Two-Slide-Up/Down |
| `TwoFixDoubleTapRecognizer.swift` | Two-Fix Index/Middle/Ring-Double-Tap |
| `TwoFixOneSlideRecognizer.swift` | Two-Fix One-Slide-Up/Down/Left/Right |
| `MultiFingerTapRecognizer.swift` | N 손가락 탭. 3 과 4 로 두 번 쓴다. 네 손가락은 착지 순서가 가리키는 순차 터치 제스처를 함께 돌려준다 |
| `MultiFingerSwipeRecognizer.swift` | Three/Four-Swipe 네 방향. 손가락 수와 임계값 묶음으로 두 번 쓴다 |
| `ThreeFingerPinchRecognizer.swift` | Three-Finger Pinch-In/Out |
| `SequentialTouchRecognizer.swift` | Pinky-To-Index, Index-To-Pinky. 착지 순서 판정 함수는 네 손가락 탭 지연 판정과 공유한다 |
| `AutoScrollSession.swift` | Left/Right-Side Scroll 시작 판정과 자동 스크롤 진행, 스크롤 억제 방향 |
| `CharacterDrawingStart.swift` | 두 손가락 그리기 시작·검증(`TwoFingerDrawingStart`), 한 손가락 그리기 시작(`OneFingerDrawingStart`) |
| `CharacterDrawingSession.swift` | 그리기 진행: 경로 구간, 힌트 기한, 종료·취소 판정 |
| `CharacterDrawingRecognizer.swift` | 시작 후보 두 개와 진행 세션을 묶고 설정 변경·클릭·`reset` 을 처리 |
| `CharacterClassifier.swift` | 경로 → 문자 판정(10절). 판정은 힌트 시점과 그리기 종료 때만 돈다 |
| `CharacterStrokeTemplates.swift` | 문자 39개의 획 템플릿(10.2절) |
| `TouchFrameScript.swift` | 테스트 헬퍼. 엔진 1 이 `touchDown` 에 `majorAxis`·`minorAxis`, 엔진 2 가 `angle` 인자를 더했다(기본값이 있어 기존 호출 호환) |

공개 API 는 `TrackpadGestureRecognizer`, `TouchFrameScript` 뿐이다. 나머지는 모두 internal 이다. 이벤트를 내지 않던 `InertGestureRecognizer` 는 2단계 시스템 대역이 사라진 뒤 쓰는 곳이 없어 3단계 리뷰에서 지웠다(그것만 쓰던 `GestureRecognizerConfiguration.disabled` 도 함께). `TouchFrameScript` 는 테스트 헬퍼지만 앱 테스트 타깃이 앱 바이너리의 심볼로 링크하므로 제품 라이브러리에 남아 있다(분리 방법은 `integration-notes.md` 10절).

## 3. 처리 흐름

### 3.1 `process(_:)`

1. 기한 정산: 대기 중인 판정(Four-Finger Tap 확인, 문자 힌트)의 기한이 프레임 timestamp 이하이면 기한이 이른 순서로 먼저 이벤트를 낸다(계약 2.7 `nextDeadline`).
2. `latestTimestamp = max(latestTimestamp, t)`.
3. 전처리(`TouchPreprocessor.prepare`). 소유 장치가 아닌 프레임이면 여기서 끝난다.
4. `isEnabled` 가 꺼져 있으면 판정하지 않는다. 전처리는 계속해서 손가락 추적을 유지한다.
5. 창 이동 모드(대기 또는 활성)가 있으면 모드만 판정한다(사양 2절 6번).
6. 진행 중인 자동 스크롤을 갱신한다. 손가락이 2개가 아니면 `.autoScroll(.ended)`.
7. 문자 그리기: 진행 중이면 세션을 갱신하고, 아니면 시작 후보 두 개(두 손가락 먼저, 한 손가락 나중. 사양 2절 2번)를 갱신한다. "모든 손가락이 떨어질 때까지 대기" 중에는 새 후보를 만들지 않는다.
8. 그리기가 보이는 동안(`.began` 이후)은 Two-Fix Double-Tap 만 판정한다(사양 2절 6번).
9. "모든 손가락이 떨어질 때까지 대기" 중이면 여기서 끝난다. 자동 스크롤과 그리기 세션은 6, 7번에서 이미 계속되었다.
10. 계열 판정과 중재(5절).
11. 필터 후 손가락이 0개인 프레임이면 터치 세션(클릭 여부, 발동 여부, 대기 표시)을 지운다.

### 3.2 전처리 (사양 2절)

순서: 소유 장치 확인 → `isInContact` 접촉만 남김 → 왼손이면 x 반전 → 손가락 추적 → 아래쪽 엄지·손바닥 → 옆 엄지.

- 장치 소유: 손가락이 있는 첫 장치가 소유자가 되고, 그 장치가 빈 프레임을 보낼 때까지 다른 장치의 프레임은 무시한다. 소유 중에 접촉이 있는 프레임을 보낸 다른 장치는 소유가 풀린 뒤에도 자기 빈 프레임(접촉 없는 프레임)을 보낼 때까지 계속 무시한다. 진행 중인 터치를 넘겨받으면 그 손가락들이 넘겨받은 순간 착지한 것으로 보여 탭이 나오기 때문이다(검토 결함 1). 소유 장치가 빈 프레임 없이 사라지면 시스템의 `reset()`(기기 목록 재생성)이 풀어 준다. `reset()` 은 무시 기록도 지운다.
- 반전을 필터보다 먼저 한다. 사양의 왼손 엄지 조건(x > 0.9)이 반전 후 x < 0.1 과 같다.
- 손가락 추적: `TrackedFinger.id` 는 엔진이 매기는 고유 번호다. 착지 시각·위치, 최대 접촉 크기(`peakSize`), 장축-단축 차, 장축, 타원 각도를 가진다.
- 아래쪽 엄지·손바닥, 옆 엄지 필터는 엔진 1 그대로다.
- `PreparedFrame.fingers` 는 필터 후, `unfilteredFingers` 는 필터 전(접촉 상태만 거름) 손가락이다. 둘 다 반전 좌표다. 문자 그리기만 `unfilteredFingers` 를 쓰고(사양 2절 2번), `RecognitionContext.surfacePosition(of:)` 로 반전을 되돌린 표면 좌표를 쓴다. 그래서 그린 경로와 `.characterDrawing` 이벤트의 점은 손잡이와 무관하게 실제 표면 좌표다.
- 손가락 수: 계열 판정은 필터 후 손가락 수를, 문자 그리기는 필터 전 손가락 수를 쓴다. 계약 2.1 의 정의(필터 전 `isInContact` 수)는 바꾸지 않는다.

## 4. 계열별 상태 머신

T 는 `tapDuration`. "정지" 는 착지(또는 기준) 위치에서 0.032 미만 이동. 엔진 1 계열(One-Fix Tap, One-Fix One-Slide, Move / Resize, One-Fix Two-Slide, Two-Fix Double-Tap, Two-Fix One-Slide)은 엔진 1 설계와 같아서 줄였다. 바뀐 것은 Three/Four-Finger Tap 의 지연 조건 하나다.

| 계열 | 시작 | 진행·취소 | 발동 |
| --- | --- | --- | --- |
| Three/Four-Finger Tap | 손가락 수가 N 으로 오름. 참여 손가락 중 가장 이른 착지 시각이 시작 | N 초과, 참여하지 않은 손가락 착지, 참여 손가락이 정지가 아니면 취소 | 손가락 1개 이하가 될 때 시작부터 T 이내. 네 손가락은 착지 순서가 순차 터치 제스처를 가리키고 그 제스처가 사용 가능할 때만 T/2 기한으로 미룬다(5.2절) |
| Three/Four-Swipe | 손가락 수가 정확히 N 이고 손가락 집합이 바뀐 프레임에 각 손가락 위치를 기준으로 기록 | 손가락 수가 N 이 아니면 기준과 직전 방향을 지움 | 세로: 모든 손가락의 세로 이동이 각각 문턱 이상이고 합이 문턱 초과. 가로도 같은 방식. 둘 다 맞으면 문턱 대비 비율이 큰 축. 왼손이면 x 부호를 되돌려 물리 방향. 직전에 낸 방향과 같으면 내지 않음. 발동하면 기준을 현재 위치로 바꿈 |
| Three-Finger Pinch | 손가락 수가 정확히 3 이고 손가락 집합이 바뀐 프레임. x+y 최소와 최대 손가락 위치를 기준으로 기록 | 손가락 수가 3 이 아니면 기준과 직전 종류를 지움 | 두 바깥 손가락의 이동 벡터 코사인 < 0.1, 왼쪽 이동 > 0.0707, 오른쪽 이동 > 0.0548, 두 손가락 거리 제곱 변화 > 0.455 × `indexRingDistance`. 늘면 Out, 줄면 In. 직전 종류와 같으면 내지 않음. 발동하면 기준을 바꿈 |
| 순차 터치 | 손가락 수가 0 에서 1 로 바뀜 | 손가락이 하나씩만 늘어야 함(둘 이상 동시 착지, 감소는 취소). 새 착지는 직전 착지 뒤 0.015초 이상, T 이내. 착지 위치 평균의 x+y 가 매번 같은 방향으로 움직여야 함. 4개가 된 뒤: 새 손가락 착지, 남은 손가락 평균 위치가 4개 시점 대비 0.1 이상 이동, 마지막 착지 뒤 T 초과면 취소 | 마지막 착지 뒤 T 안에 손가락이 0개. 평균이 오른쪽 위로 갔으면 Index-To-Pinky, 왼쪽 아래면 Pinky-To-Index. 떼는 순서는 자유 |
| Side Scroll (자동 스크롤) | 손가락 수가 2 로 오른 프레임, 두 손가락이 모두 물리 x < 0.08(왼쪽) 또는 > 0.92(오른쪽), 떼는 중(`breakTouch`)이 아님, 해당 제스처가 사용 가능 → `.began(edge)`. 기준 = 두 손가락 평균 y | 매 프레임 값 = 400 × (평균 y − 기준)³. 한 번이라도 0.1 이상이 되기 전에는 0(데드존). 값이 0 이 아니고 직전 이벤트(`.began` 또는 `.changed`) 뒤 0.01초 이상이면 `.changed(verticalPixels:)`. 양수가 위쪽 | 손가락이 2개가 아니면 `.ended`. 구성 끔, `reset`, 창 이동 모드 진입에서도 `.ended` |
| 두 손가락 그리기 시작 | 필터 전 손가락 수가 2 미만에서 2 로. x 간격 > `indexRingDistance` 이고 < 0.65, y 간격 < 0.6, 두 손가락 y > 0.14, 버튼 안 눌림, 손바닥 쌍이 아님 | 손가락 수나 손가락이 바뀌면 조용히 버림. 두 손가락 중점이 직전 점에서 0.0141 넘게 움직일 때마다 점 추가 | 점 6개(구간 5개)에서 검증: 두 손가락이 각자 시작점에서 0.0548 이상 이동, 거리 제곱 변화 < 0.13 → `.began(.twoFinger, path:)`. 실패하면 조용히 버림 |
| 한 손가락 그리기 시작 | 필터 전 손가락 수가 1 에서 2 로, 먼저 있던 손가락이 남음. x 간격 > `indexRingDistance` 이고 < 0.65, y 간격 < 0.5, 버튼 안 눌림 | 둘째 착지 뒤 T 초과, 어느 손가락이든 정지가 아님, 다른 손가락 착지면 버림 | 둘 중 하나가 떨어져 1개가 된 첫 프레임, 둘째 손가락 최대 크기 > `sensitivity / 10` → `.began(.oneFinger, path: [])` 와 `.extended(남은 손가락 위치)` |
| 그리기 진행 | 위 두 시작 중 하나 | 그리는 점(두 손가락 중점 또는 한 손가락)이 0.0141 넘게 움직이면 `.extended`. 힌트가 보이던 중이면 그 앞에 `.hintCleared`. 마지막 이동 뒤 0.3초가 되면 `.hinted(판정)`(점 2개 이상일 때) | 손가락 수가 방식의 수보다 줄면 `.ended(판정)`, 판정 문자가 사용 가능하면 이어서 `.discrete(.character)`. 늘면 `.cancelled` |

## 5. 우선순위와 중재 (한곳: `TrackpadGestureRecognizer.recognize`, `recognizeGestures`)

1. 창 이동 모드가 대기 또는 활성이면 다른 계열은 프레임을 보지 않는다. 대기 중에 필터 후 손가락이 0개가 되면 대기 모드를 이벤트 없이 버린다(3단계 결정, 검토 10절 4번). 다음 터치는 처음부터 판정한다.
2. 진행 중인 자동 스크롤과 그리기 세션은 "손가락이 모두 떨어질 때까지 대기" 와 무관하게 계속된다. 새 시작만 막힌다.
3. 그리기가 보이는 동안은 Two-Fix Double-Tap 만 판정한다. `.began` 때 다른 계열 상태를 새로 만들어, 그리기가 끝난 뒤 오래된 상태로 판정하지 않게 한다.
4. One-Fix One-Slide 진입이 성립하고 사용 가능하면 모드로 들어가고, 모든 계열과 그리기 시작 후보를 버리고, 자동 스크롤이 있으면 `.ended` 를 낸다. 그 프레임의 다른 판정은 하지 않는다.
5. 이산 계열(One-Fix Tap, One-Fix Two-Slide, Two-Fix Double-Tap, Two-Fix One-Slide, Three/Four-Swipe, Three-Finger Pinch, 순차 터치)은 매 프레임 모두 상태를 갱신하고, 결과는 `availableGestures` 에 있는 것만 남긴다. 사용할 수 없는 제스처는 다른 제스처를 가리지 않는다.
6. 탭 계열(Three/Four-Finger Tap)은 같은 프레임에 다른 이산 제스처가 없고, 이번 터치 세션에 발동한 제스처(자동 스크롤과 그리기 시작 포함)가 없고, 클릭이 없을 때만 낸다.
7. 두 손가락 탭과 One-Fix Tap, One-Fix Tap 과 One-Fix One-Slide, Two-Fix 계열과 One-Fix Two-Slide 는 엔진 1 대로 각 상태 머신 조건으로 갈린다. 문자 그리기와 One-Fix Tap 은 x 간격(`indexRingDistance`)으로, 자동 스크롤과 그리기는 x 간격(0.08 띠 안 대 0.33 초과)으로 갈린다.
8. 모드 종료, 인식 다시 켬, 왼손·오른손 변경 뒤에는 모든 손가락이 떨어질 때까지 새 제스처를 판정하지 않는다.
9. 탭 단계는 실제 착지·떼기만 센다. One-Fix Tap 의 발동, Two-Fix Double-Tap 의 착지 두 번과 떼기 두 번, Move / Resize 전환 탭의 시작과 끝은 `RecognitionContext.hasLandedFinger`(필터 후 손가락 중 직전 프레임의 필터 전 손가락에 없던 것이 있음)나 `hasLiftedFinger`(직전 필터 후 손가락 중 이번 필터 전 손가락에 없는 것이 있음)가 참일 때만 진행한다. 옆 엄지 필터는 매 프레임 다시 판정하므로 경계에 놓인 엄지가 필터 안팎을 오가며 손가락 수를 바꾸는데, 이것을 탭으로 세지 않으려는 것이다(검토 결함 3). Three/Four-Finger Tap 과 순차 터치는 착지 시각으로 시간을 재므로 오래 놓인 손가락의 떨림에 걸리지 않는다.

### 5.1 세 손가락·네 손가락 계열의 우선순위와 취소

| 경합 | 결과 | 진 쪽의 처리 | 근거 |
| --- | --- | --- | --- |
| Three-Swipe 와 Three-Finger Pinch 가 같은 프레임에 성립 | Swipe | Pinch 결과를 버린다. 핀치 상태는 발동한 것처럼 기준을 갱신한 채로 둔다 | 사양 3.4 "스와이프가 먼저 맞으면 핀치 검사는 건너뛴다" |
| 위 상황에서 Swipe 가 사용 불가 | Pinch | 없음 | 5절 5번 |
| Three/Four-Finger Tap 과 다른 이산 제스처(스와이프, 핀치, 순차 터치, Two-Fix, One-Fix Two-Slide)가 같은 프레임이나 같은 터치 세션 | 다른 제스처 | 탭을 내지 않는다 | 엔진 1 세션 규칙 |
| Three/Four-Finger Tap 과 스와이프·핀치 | 움직였으면 스와이프·핀치만 가능 | 참여 손가락이 0.032 이상 움직이면 탭 후보 취소 | 사양 3.4 |
| Four-Finger Tap 과 순차 터치, 손가락이 한꺼번에 떨어짐(4 → 0) | 순차 터치 | 같은 프레임 규칙(6번)으로 탭을 내지 않는다 | 사양 3.5 "같은 시퀀스에서 Four-Finger Tap 이 따라 발동하지 않는다" |
| Four-Finger Tap 과 순차 터치, 손가락이 1개를 남기고 떨어짐 | 먼저 확정되는 쪽 | 탭은 T/2 기한으로 미룬다. 그 사이 순차 터치가 발동하면 기한을 지운다. 기한이 먼저 오면 탭을 내고 순차 터치 상태를 지운다 | 사양 3.4 의 T/2 확인 |
| Four-Finger Tap 지연 조건 | 착지 시각이 모두 다르고 착지 위치 평균이 한 방향으로 움직였으며, 그 방향의 순차 터치 제스처가 사용 가능할 때만 | 그 밖의 네 손가락 탭은 바로 낸다 | 엔진 1 위험 1번(지연 조건이 넓음)을 좁혔다. 9.2절 |
| 순차 터치와 Three-Finger Tap | 순차 터치 진행 | 넷째 손가락 착지로 세 손가락 탭 후보가 취소된다(N 초과) | 사양 3.4 "4개 이상이면 취소" |
| 순차 터치와 Four-Swipe | 스와이프 | 평균 이동 0.1 이상에서 순차 터치 취소. 스와이프는 손가락당 0.07~0.08, 합 0.40~0.46 이 필요해 순차 터치가 먼저 취소된다 | 사양 3.5 |
| Two-Fix Double-Tap·One-Slide 와 Three-Swipe·Pinch | 움직임에 따라 갈림 | Two-Fix 는 놓인 두 손가락이 정지해야 하고, 스와이프는 세 손가락 모두, 핀치는 바깥 두 손가락이 움직여야 해서 동시에 성립하지 않는다 | 상태 머신 조건 |
| One-Fix Two-Slide 와 Three-Swipe·Pinch | 움직임에 따라 갈림 | 고정 손가락(x+y 최소)이 정지해야 하므로 세 손가락 스와이프·핀치(왼쪽 바깥 손가락 이동)와 배타 | 상태 머신 조건 |
| 손가락 4개 | 네 손가락 계열만 | 세 손가락 계열(탭, 스와이프, 핀치, Two-Fix, One-Fix Two-Slide)은 기준을 지우거나 비활성 | 각 계열의 손가락 수 조건 |
| 손가락 5개 이상 | 없음 | 네 손가락 계열도 손가락 수 조건으로 멈춘다 | 사양 3.4 "5개 이상이면 취소" |

## 6. 클릭 (`buttonDown`, `buttonUp`)

`buttonDown` 순서
1. 기한 정산(이벤트는 `ClickAssessment.events` 로 나간다), `latestTimestamp` 갱신, 눌린 버튼 기록.
2. 인식이 꺼져 있으면 `.pass`, `clickGesture` 없음.
3. 손가락이 있으면 이번 터치 세션에 클릭 표시.
4. 창 이동 모드가 있으면 `.suppress`. 활성이면 `.windowManipulation(.ended)`, 대기면 이벤트 없이 버린다. 이후 손가락이 모두 떨어질 때까지 대기.
5. 그리기가 보이는 중이면 `.suppress` + `.characterDrawing(.cancelled)`(사양 4절).
6. 아직 검증 전인 그리기 시작 후보는 조용히 버리고 클릭은 아래 규칙대로 판정한다. 넓게 벌린 두 손가락의 보조 클릭을 막지 않기 위해서다.
7. `clickGesture` 는 마지막 프레임의 필터 후 손가락 수가 3 이면 `.threeFingerClick`, 4 면 `.fourFingerClick`.
8. 왼쪽 버튼이고, One-Fix Left/Right-Tap 중 하나라도 사용 가능하고, One-Fix Tap 후보가 대기 중이거나 마지막 발동 후 0.05초 이내면 `.suppress`. 사양 4절은 왼쪽 마우스 다운만 삼킨다. 오른쪽(보조)·가운데 클릭은 통과한다(검토 결함 2).

- 자동 스크롤 중 클릭은 사양에 규칙이 없어 자동 스크롤을 끝내지 않는다.
- 눌림 상태는 왼쪽·오른쪽 구분 없이 "버튼이 하나라도 눌려 있음" 으로 쓴다(One-Fix-Press 변형, One-Fix One-Slide 취소, 그리기 시작 조건).
- `buttonUp` 은 기한 정산과 눌림 해제만 한다.

## 7. 시간 판정, 스크롤 판정, 구성 변경

- `nextDeadline` 은 Four-Finger Tap 확인 기한과 그리기 힌트 기한 중 이른 것이다. `settleDeadlines(at:)` 는 기한이 지난 것을 이른 순서로 모두 정산한다(같으면 Four-Finger Tap 먼저). 힌트를 낸 뒤에는 다음 움직임 전까지 힌트 기한이 없다.
- `process`, `buttonDown`, `buttonUp`, `cancelWindowManipulation`, `advance` 는 timestamp 가 기한 이상이면 먼저 정산한다. `advance(to:)` 는 `latestTimestamp` 이하이면 아무것도 바꾸지 않는다.
- `assessScroll` 은 이벤트를 돌려줄 수 없어 기한을 정산하지 않고 `latestTimestamp` 도 갱신하지 않는다(엔진 1 결정, 메인에 문구 정정 요청됨). 판정
  - 인식이 꺼져 있으면 `.pass`.
  - 자동 스크롤 중이면 실제 스크롤의 세로 값과 현재 자동 스크롤 값의 곱이 양수일 때만 `.pass`. 반대 방향, 세로 0, 데드존을 벗어나기 전은 `.suppress`.
  - 아니면 연속 스크롤(`ScrollSample.isContinuous`)이고, 마지막 프레임의 필터 후 손가락이 정확히 3개이고, Three-Swipe 네 방향 중 하나라도 사용 가능하면 `.suppress`. 휠 스크롤은 통과한다(3단계 결정, 검토 10절 7번).
  - 그 밖에는 `.pass`.
- 자동 스크롤의 `.changed` 는 프레임에서만 나온다. 손가락이 닿아 있는 동안 기기는 프레임을 계속 보내므로(플랫폼 노트 a4) 기한이 필요 없다.
- `configure`
  - `isEnabled` 끔: 활성 모드면 `.windowManipulation(.ended)`, 자동 스크롤이면 `.autoScroll(.ended)`, 보이는 그리기면 `.characterDrawing(.cancelled)`. 대기 모드와 그리기 시작 후보는 조용히 버림. 계열·기한 초기화.
  - 문자 인식이 꺼지거나 진행 중인 그리기 방식이 꺼지면 `.characterDrawing(.cancelled)`. 꺼진 방식의 시작 후보는 버린다. 다른 방식만 바뀌면 진행 중인 그리기는 계속된다.
  - 켬으로 바뀜: 손가락이 있으면 모두 떨어질 때까지 대기.
  - 왼손·오른손 변경: 추적 중인 손가락을 잊고, 계열과 그리기 시작 후보를 버리고, 대기. 자동 스크롤과 보이는 그리기는 손가락 번호를 쓰지 않으므로 계속된다(계약 2.7 은 이 경우 끝내지 않는다).
  - `availableGestures` 변경: 진행 중인 모드·자동 스크롤·그리기를 끝내지 않는다. 다음 발동·진입부터 적용된다.
- `cancelWindowManipulation(at:)`: 활성 모드만 끝낸다.
- `reset()`: 위 종료 이벤트(모드, 자동 스크롤, 그리기)를 내고 그 밖의 모든 상태를 지운다. `latestTimestamp` 는 유지한다.

## 8. 임계값 (`GestureThresholds`, 분류기 상수)

근거 수준: `사양 코드` 는 사양 문서가 `[코드]` 로 적은 값, `추정` 은 사양에 없거나 해석이 들어간 값, `측정` 은 합성 입력으로 이 저장소에서 고른 값. 모두 실기 검증 전이다. 거리는 정규화 좌표이고, 사양이 제곱으로 적은 값은 `제곱값.squareRoot()` 로 둔다.

### 8.1 엔진 1

| 상수 | 값 | 쓰는 곳 | 근거 |
| --- | --- | --- | --- |
| `stationaryTolerance` | √0.001 ≈ 0.0316 | 탭류 정지, Two-Fix 위치 일치, 모드 전환·종료 탭, 한 손가락 그리기 시작 정지 | 사양 코드 |
| `thumbEdgeBand` | 0.1 | 옆 엄지 x, 아래 엄지 y | 사양 코드 |
| `sideThumbMinimumGap` | 0.25 | 옆 엄지 x 간격 | 사양 코드 |
| `palmMinimumAxisDifference` | 5.5 | 손바닥 장축-단축 차 | 사양 코드. 단위 미확인 |
| `bottomThumbMinimumDrop` | 0.4 | 아래 엄지와 나머지 최저 y 차 | 사양 코드 |
| `oneFixTapMinimumRestDuration` | 0.06초 | 고정 손가락 최소 선착 | 사양 코드 |
| `oneFixTapMaximumFingerDistance` | √0.15 ≈ 0.387 | One-Fix Tap 두 손가락 거리 | 사양 코드 |
| `oneFixTapClickSuppressionWindow` | 0.05초 | 발동 직후 클릭 억제 | 사양 코드(범위는 포크 방식으로 좁힘) |
| `oneFixSlideMaximumFingerDistance` | √0.2 ≈ 0.447 | One-Fix One-Slide 시작 거리 | 사양 코드 |
| `oneFixSlideFixedFingerTolerance` | 0.01 | 고정 손가락 허용 이동 | 사양 코드 |
| `oneFixSlideMinimumTravel` | √0.012 ≈ 0.110 | 슬라이드 최소 이동 | 사양 코드 |
| `oneFixSlideMaximumAxisCosine` | 0.8 | 벌리기·모으기 배제 | 사양 코드 |
| `oneFixSlideDurationInTapDurations` | 2 (× T) | 진입 제한 시간 | 사양 코드 |
| `modeToggleMinimumContactSize` | 0.1 | 모드 전환 탭 크기 | 사양 코드 |
| `oneFixTwoSlideThumbGap` | 0.35 | 엄지 의심 x 차(3개) | 사양 코드 |
| `oneFixTwoSlideFourFingerThumbGap` | 0.45 | 엄지 의심 x 차(4개) | 사양 코드 |
| `oneFixTwoSlideMeanTravel` | √0.018 ≈ 0.134 | 두 손가락 평균 이동 | 사양 코드 |
| `oneFixTwoSlideFingerTravel` | 0.1 | 각 손가락 이동 | 사양 코드 |
| `twoFixTapMinimumContactSize` | 0.15 | Two-Fix 탭 크기 | 사양 코드 |
| `twoFixSlideMaximumRestingDistance` | √0.1 ≈ 0.316 | 두 고정 손가락 간격 | 사양 코드 |
| `twoFixSlideStopDistance` | 0.002 | "멈춤" 판정 프레임 간 이동 | 추정 |
| Two-Fix One-Slide 가로/세로 | 0.07 / 0.08 (× `indexRingDistance / 0.33`) | 발동 | 사양 코드 |
| `fourFingerTapConfirmationInTapDurations` | 0.5 (× T) | Four-Finger Tap 확인 지연 | 사양 코드. 적용 조건은 5.1절 |
| `contactSizePerSensitivity` | 0.1 | 새 손가락 최소 크기 = `sensitivity × 0.1` | 사양 코드 |

### 8.2 엔진 2

| 상수 | 값 | 쓰는 곳 | 근거 |
| --- | --- | --- | --- |
| `threeFingerSwipe` | 손가락당 세로 0.08, 세로 합 0.35, 손가락당 가로 0.06, 가로 합 0.30 | Three-Swipe | 사양 코드 |
| `fourFingerSwipe` | 손가락당 세로 0.08, 세로 합 0.46, 손가락당 가로 0.07, 가로 합 0.40 | Four-Swipe | 사양 코드 |
| `pinchMaximumOuterFingerCosine` | 0.1 | 바깥 두 손가락 이동 방향 | 사양 코드 |
| `pinchLeftFingerMinimumTravel` | √0.005 ≈ 0.0707 | 왼쪽 바깥 손가락 이동 | 사양 코드 |
| `pinchRightFingerMinimumTravel` | √0.003 ≈ 0.0548 | 오른쪽 바깥 손가락 이동 | 사양 코드 |
| `pinchSquaredSpreadChangePerIndexRingDistance` | 0.455 (× `indexRingDistance`, 기본 0.150) | 거리 제곱 변화 | 사양 코드. 식 해석은 9.2절 |
| `sequentialTouchMinimumLandingGap` | 0.015초 | 순차 터치 착지 간격 하한 | 추정. 9.2절 |
| `sequentialTouchMaximumMeanDrift` | 0.1 | 4개 착지 뒤 평균 이동 상한 | 사양 코드 |
| `sideScrollEdgeBand` | 0.08 | 가장자리 띠(물리 x) | 사양 코드 |
| `autoScrollPixelsPerCubedTravel` | 400 | 스크롤 값 = 400 × 이동³ | 사양 코드 |
| `autoScrollDeadZonePixels` | 0.1 | 처음 임계 | 사양 코드 |
| `autoScrollMinimumInterval` | 0.01초 | `.changed` 간격 | 사양 코드, 계약 2.3 |
| `drawingMaximumHorizontalSpread` | 0.65 | 그리기 시작 x 간격 상한(두 방식) | 사양 코드 |
| `twoFingerDrawingMaximumVerticalSpread` | 0.6 | 두 손가락 그리기 y 간격 | 사양 코드 |
| `oneFingerDrawingMaximumVerticalSpread` | 0.5 | 한 손가락 그리기 y 간격 | 사양 코드 |
| `twoFingerDrawingMinimumY` | 0.14 | 두 손가락 그리기 최저 y | 사양 코드 |
| `drawingPalmMinimumMajorAxis` | 11 | 손바닥 쌍 장축 | 사양 코드. 단위 미확인 |
| `drawingPalmMinimumAngleDifference` | π/6 (30°) | 손바닥 쌍 "각도가 벌어짐" | 추정. 사양에 수치 없음 |
| `drawingSegmentLength` | √0.0002 ≈ 0.0141 | 경로 점 간격 | 사양 코드 |
| `twoFingerDrawingValidationSegmentCount` | 5 | 검증 시점 | 사양 코드 |
| `twoFingerDrawingValidationFingerTravel` | √0.003 ≈ 0.0548 | 검증 시 각 손가락 이동 | 사양 코드 |
| `twoFingerDrawingMaximumSquaredSpreadChange` | 0.13 | 검증 시 거리 제곱 변화 상한 | 사양 코드 |
| `drawingHintDelay` | 0.3초 | 힌트 | 사양 코드, 계약 2.3 |
| `CharacterClassifier.sampleCount` | 32 | 판정 특징 수 | 측정 |
| `CharacterClassifier.warpingWindow` | 8 | DTW 대역 | 측정. 6~10 에서 결과 같음 |
| `CharacterClassifier.directionWeight` | 0.35 | 위치 대 방향 가중 | 측정. 0.2·0.35·0.5·0.7 비교 |
| `CharacterClassifier.maximumMatchDistance` | 0.32 | 이 거리 초과면 `?` | 측정 |
| `CharacterDrawingSession.uncorrectedAspectRatio` | 1 | 프레임에 표면 크기가 없을 때 종횡비 | 추정 |

## 9. 사양 해석과 결정 (`[추정]`)

### 9.1 엔진 1

- 접촉 크기 검사는 그 손가락의 최대 크기로 한다. One-Fix Tap 은 뗄 때, Two-Fix 는 두 번의 뗌 직전 프레임, 한 손가락 그리기는 시작 성립 직전까지의 최대 크기를 본다.
- Three/Four-Finger Tap 의 "거의 동시에" 는 참여 손가락 중 가장 이른 착지부터 T 이내에 1개 이하가 되는 것으로 해석했다.
- One-Fix One-Slide 의 "슬라이드 손가락이 고정보다 오른쪽" 은 시작 위치로 본다.
- Two-Fix One-Slide 의 Left/Right 는 왼손 모드에서도 물리 방향이다.
- 모드 종료 탭은 모드 중 0 → 1 로 새로 닿은 손가락만 대상이다.
- 바인딩이 없는 이산 제스처는 내지 않는다(계약 2.7 이 허용하는 "판정 생략").

### 9.2 엔진 2: 트랙패드 제스처

- 스와이프의 Left/Right 는 왼손 모드에서도 물리 방향이다. 사양은 모든 판정에 x 반전을 쓰라고만 적었고, 그대로 두면 왼손 사용자의 왼쪽 스와이프가 Right 로 나온다. Two-Fix One-Slide 와 같은 결정이다.
- 스와이프는 세로·가로가 둘 다 성립하면 문턱 대비 비율이 큰 축을 고른다. 사양에 규칙이 없다. 가로·세로 문턱이 정규화 단위에서 이미 다르므로 비율로 비교한다.
- 스와이프와 핀치의 "같은 방향(종류)은 반복하지 않음" 은 직전에 낸 것만 막는 것으로 해석했다(위 → 아래 → 위는 가능). 기준은 발동할 때만 갱신한다. 그래서 같은 방향으로 계속 움직인 뒤 되돌아오면 마지막 발동 위치를 문턱만큼 지나야 반대 방향이 나온다.
- 핀치 문턱: 사양은 "0.455 × (`indexRingDistance` / 0.33) 초과(기본 약 0.15)" 라고 적었는데 앞 식의 기본값은 0.455 다. 괄호의 기본값 0.15 = 0.455 × 0.33 과 2절 "값 / 0.33 비율" 을 함께 만족하는 식은 0.455 × `indexRingDistance` 다. 이것을 쓴다.
- 핀치의 "가장 왼쪽·오른쪽 손가락" 은 다른 절처럼 x+y 순위로 본다.
- 순차 터치의 착지 간격 하한 0.015초는 사양에 없다. 엔진 1 위험 1번이 지적했듯 실제 네 손가락 탭도 프레임 단위로 한 개씩 닿는 일이 많고, 무작위 착지 순서 중 약 1/6 이 평균 이동 방향 조건을 만족한다. 하한이 없으면 그런 네 손가락 탭이 Minimize, Zoom(기본 바인딩)으로 바뀐다. 한 프레임(약 8ms) 간격은 동시 착지로, 두 프레임 이상은 의도한 순서로 본다. 실기에서 다시 맞춘다.
- 순차 터치 방향은 착지 위치 평균으로 판정한다. 사양은 "전체 손가락의 평균 위치" 라고만 적었다. 손가락은 놓인 채 기다리므로 차이가 없고, 같은 함수를 네 손가락 탭 지연 판정에서 쓸 수 있다.
- 순차 터치의 떼기는 한꺼번에가 아니어도 된다. 마지막 착지 뒤 T 안에 0개가 되면 발동한다. "도중에 손가락 수가 줄면 취소" 는 4개가 되기 전 구간으로 해석했다. 4개 뒤의 이동 검사는 남은 손가락들의 평균을 그 손가락들의 4개 시점 위치 평균과 비교한다. 떼는 동안 평균이 바뀌어 취소되지 않게 하려는 것이다.
- Four-Finger Tap 지연 조건을 좁혔다. 엔진 1 은 "네 착지 시각이 모두 다름" 이면 늘 T/2 미뤘다. 엔진 2 는 착지 순서가 순차 터치 방향을 이루고(시각 하한은 보지 않음) 그 제스처가 사용 가능할 때만 미룬다. 시각 하한을 지연 조건에서 빼 둔 것은, 실기 튜닝으로 하한을 낮춰도 두 제스처가 함께 나오지 않게 하려는 것이다. 대가로 한 프레임 간격으로 순서대로 닿은 네 손가락 탭(엔진 1 테스트의 입력)은 여전히 T/2 늦게 나온다.
- Side Scroll 시작은 손가락 수가 2 로 오른 프레임에서만 보고, 떼는 중인 손가락이 있으면 시작하지 않는다. `reset()` 직후 첫 프레임이 떼는 중인 두 손가락이면 새 터치로 오인해 `.began`/`.ended` 를 내는 문제가 있어서다.
- Side Scroll 은 손가락이 띠를 벗어나도 끝나지 않는다. 사양의 종료 조건은 손가락 수뿐이다.
- 자동 스크롤 값은 `.changed` 한 번의 양이다. 사양처럼 경과 시간으로 나누지 않는다.
- 세 손가락 스와이프 중 스크롤 억제: "스와이프 중" 을 "마지막 프레임에 필터 후 손가락이 정확히 3개이고 Three-Swipe 가 하나라도 사용 가능" 으로 해석했다. 세 손가락이 닿아 있을 때 나오는 스크롤은 시스템의 두 손가락 스크롤이 남은 것이라고 본다. 3단계에서 연속 스크롤에만 적용하도록 좁혔다. 세 손가락을 올린 채 외장 마우스 휠을 굴리는 경우를 막지 않기 위해서다.

### 9.3 엔진 2: 문자 그리기

- 그리기는 필터 전 손가락과 반전 전 표면 좌표를 쓴다(사양 2절 2번은 필터·반전보다 먼저 돈다). 왼손 모드에서도 그린 모양이 화면에 보이는 모양과 같다.
- 손바닥 쌍의 "각도가 서로 벌어짐" 은 두 타원 방향 차(π 주기)가 30° 이상인 것으로 정했다. 수치는 추정이다.
- 두 손가락 그리기의 종료: 사양은 "셋째 손가락이 닿은 경우" 만 결과를 버린다. 손가락이 늘어난 모든 경우(3개 이상)를 `.cancelled` 로 했다.
- 검증 전의 두 손가락 후보는 다른 계열을 막지 않는다. 넓게 벌린 두 손가락 스크롤·클릭이 판정되는 동안 다른 제스처를 끄면 오히려 엔진 1 의 상태 머신이 오래된 상태를 갖게 된다. 검증 조건(두 손가락 모두 이동)이 One-Fix 계열 조건(고정 손가락 정지)과 배타라 실제 충돌은 없다.
- 한 손가락 그리기는 `.began(.oneFinger, path: [])` 바로 뒤에 같은 호출에서 `.extended(시작점)` 을 낸다. 계약의 "시작 즉시 빈 경로" 를 지키면서 표시기가 첫 점부터 그릴 수 있게 하려는 것이다.
- 힌트는 경로 점이 2개 이상일 때만 건다. 한 손가락 그리기를 시작만 하고 멈춘 경우 `?` 를 띄우지 않는다.
- 점수 기반 취소(-5)는 만들지 않았다. 판정을 매 구간이 아니라 힌트와 종료 때만 하므로(요구 사항) 진행 중 점수가 없다. 대신 종료 때 일치 거리가 0.32 를 넘으면 `.ended(nil)` 이고 액션이 없다. 사용자에게는 그리기 창이 중간에 사라지는 대신 `?` 로 끝나는 차이가 있다.
- 판정한 문자가 `availableGestures` 에 없으면 `.ended(문자)` 만 내고 `.discrete` 는 내지 않는다. 표시기는 무엇으로 인식됐는지 보여 줄 수 있고, 액션은 없다.

## 10. 문자 인식 방식과 템플릿 근거

### 10.1 방식

사양 6.4 는 다른 알고리즘(예: DTW)을 허용한다. 엔진은 Jitouch 의 구간별 점수 누적 대신 다음을 쓴다.

1. 경로(표면 좌표)의 x 에 표면 폭/높이 비(내장 156/96)를 곱해 물리 비율로 만든다. 프레임에 표면 크기가 없으면 보정하지 않는다.
2. 경로 길이를 따라 같은 간격의 점 33개로 다시 뽑는다. 속도와 구간 수가 결과에 영향을 주지 않게 하려는 것이다.
3. 경계 상자 중심으로 옮기고 긴 변으로 나눠 [-0.5, 0.5] 안에 넣는다(종횡비 유지). 이웃 두 점마다 특징 하나(중점 위치, 단위 방향)를 만든다. 특징 32개.
4. 템플릿 39개도 같은 방법으로 특징을 만든다(정적 상수, 한 번 계산).
5. 입력과 템플릿 사이를 대역 8 의 DTW 로 맞춘다. 칸 비용 = 위치 거리 + 0.35 × 방향 벡터 차. 누적 비용 / 32 가 일치 거리다.
6. 가장 가까운 템플릿을 고른다. 같으면 `CharacterGesture.allCases` 순서가 앞인 것. 거리가 0.32 를 넘으면 `nil`.

- 위치 항이 획의 비율과 순서를, 방향 항이 각도를 맡는다. DTW 는 획 길이 비율이 템플릿과 달라도 맞춘다.
- 사양 6.4 의 추가 규칙(D/P 끝점 높이, N, Y, O/G 끝점, 납작·홀쭉한 경로에서 T·F·Left-Up·Right-Up 과 L·Up-Left·Up-Right 제외)은 넣지 않았다. 위치 항이 같은 구분을 한다. 처음에는 납작·홀쭉 규칙을 넣었으나 돌연변이 검사에서 규칙을 꺼도 결과가 바뀌는 입력이 없어 지웠다. 그 규칙이 노린 경우(짧은 꺾임이 붙은 직선)는 `testShortHooksDoNotTurnStraightStrokesIntoCorners` 가 확인한다.
- 비용: 판정 한 번에 DTW 39 × 32 × 17 칸. 313점 경로 기준 release 0.09ms, debug 2.3ms(스크래치에서 300회 평균). 판정은 힌트 시점과 그리기 종료 프레임에만 돈다. 클릭 경로(`buttonDown`)에서는 힌트 기한이 클릭 시각 이하로 남아 있을 때만 기한 정산 과정에서 한 번 돈다(`[.hinted(x), .cancelled]`).
- 결정성: 난수와 시계가 없다. 같은 경로면 같은 결과다.

### 10.2 템플릿

`CharacterStrokeTemplates.swift` 의 점 목록이다. 단위 상자, y 위쪽. 근거는 사양 6.3 의 획 순서표뿐이고 Jitouch 소스는 보지 않았다. 각 문자는 표의 8방향 획 순서를 그 순서대로 따르는 꺾은선이다. 둥근 글자는 표의 대각 획 사이를 몇 점으로 둥글렸다.

- 둥근 정도: C, D, G, O 는 처음에 원호로 만들었더니 표의 각진 획(예: O = 마름모)으로 그린 입력과 거리가 커서 다른 글자와의 차이가 0.03 까지 줄었다. 그래서 원과 마름모 사이 모양으로 바꿨다. 각진 입력과 원호 입력 모두에서 차이가 0.09 이상이다.
- 표만으로 모양이 정해지지 않은 것
  - H = 아래, 위, 오른쪽, 아래: 왼쪽 세로획을 내려갔다가 가운데까지 되짚어 올라가 오른쪽으로 건너간 뒤 내려가는 h 모양으로 했다.
  - K = 왼쪽 아래, 위, 오른쪽 아래: 오른쪽 위에서 왼쪽 가운데로 내려오고, 세로획 위쪽 일부를 올라간 뒤 오른쪽 아래로 내려가는 모양으로 했다.
  - T = 오른쪽, 아래: 가로획 끝에서 내려오는 ㄱ 모양이다. 한 획으로는 가운데 세로획을 그릴 수 없다.
  - Q = O 와 같은 네 획 뒤 오른쪽 아래: O 를 닫은 위쪽 점에서 오른쪽 아래 바깥으로 나가는 꼬리를 붙였다.
  - Y = 오른쪽 아래, 오른쪽 위, 왼쪽 아래: 마지막 획이 가운데를 지나 아래까지 내려간다.
  - Left-Right 와 Right-Left 는 같은 선을 되짚는다.
- 대각 획의 각도: 사양은 문자마다 -45°~-60° 처럼 다르다고 적었다. 템플릿은 글자 모양에서 나온 각도를 쓰고, M 은 표의 "60° 부근" 을 따라 좁게 했다.

### 10.3 튜닝 기록 (합성 입력, 스크래치 진단)

입력: 각 문자의 이상적인 획(테스트의 `IdealStroke`, 표를 꺾은선으로 옮긴 것) × {기본, 20mm, 45mm, 60mm/s, 450mm/s, 잡음 1mm 시드 4개}, 둥근 글자 12개의 원호 입력 × {잡음 없음, 잡음 1mm 시드 3개}. 무작위 낙서 60개(4~9획).

| 항목 | 결과 |
| --- | --- |
| 오판정 | 0 |
| 정답과 다른 글자의 최소 거리 차 | 0.094 (원호 C 대 E) |
| 정답 거리 최댓값 | 0.244 |
| 낙서의 최근접 거리 | 최소 0.176, 하위 10% 0.377. 문턱 0.32 에서 일부 낙서는 글자로 인식된다 |
| 방향 가중 0.2 / 0.35 / 0.5 / 0.7 | 최소 차 0.043 / 0.059 / 0.051 / 0.043 (템플릿 조정 전). 0.35 선택 |

## 11. 3단계 통합과 다른 트랙에 알릴 점

3단계 통합에서 아래 항목은 계약 문구(`architecture.md` 개정 3, GestureCore 문서 주석)에 반영했고, 시스템 계층이 그대로 지키는지 전체 경로 테스트(`Tests/Gestures/Integration`)로 확인했다. 결과는 `docs/memory/integration-notes.md` 에 있다.

- 연속 이벤트 짝: 자동 스크롤 `.began` 뒤 `.ended` 는 손가락 수 변화, 구성 끔, `reset`, 창 이동 모드 진입에서 정확히 한 번 온다. 그리기 `.began` 뒤 `.ended` 또는 `.cancelled` 는 손가락 수 변화, 클릭, 구성 변경(9.3절, 7절), `reset` 에서 정확히 한 번 온다.
- 한 손가락 그리기는 `.began(.oneFinger, path: [])` 와 `.extended(시작점)` 이 같은 호출에서 온다. 시스템은 `.began` 에서 커서를 저장·숨긴다(계약 4절 5번).
- `.ended(문자)` 다음에 `.discrete(.character(문자))` 가 오지 않을 수 있다(바인딩 없음). `.ended(nil)` 은 인식 실패다.
- 자동 스크롤 `.changed` 값은 한 번 post 할 픽셀 양이고 프레임마다(0.01초 이상 간격) 온다. 양수가 콘텐츠 위쪽.
- `assessScroll` 은 자동 스크롤 중의 반대·0 방향, 세 손가락이 닿아 있는 동안(Three-Swipe 바인딩이 있을 때)의 연속 스크롤을 `.suppress` 한다. 두 손가락 그리기 중 시스템 두 손가락 스크롤은 억제하지 않는다(사양에 규칙 없음).
- 엔진 1 의 알림(바인딩 없는 이산 제스처는 나오지 않음, 장치 소유와 `reset()`, `ClickAssessment.events` 는 disposition 과 무관하게 처리)은 그대로다.
- 검토 반영: 다른 장치가 입력을 쥔 동안 시작된 터치는 그 장치의 빈 프레임까지 무시한다. 브리지는 장치마다 마지막 빈 프레임을 빠뜨리지 않고 넘겨야 한다. One-Fix 탭 대기 중 클릭 억제는 왼쪽 버튼에만 적용된다.
- 검토에서 시스템 트랙에 넘긴 판단(클릭 출처, 휠 스크롤, 엄지·세 손가락 오므리기 충돌 안내)은 `docs/memory/engine-review.md` 10절에 있다.

## 12. 테스트 구성 (`Tests/GestureEngineTests`)

| 파일 | 내용 |
| --- | --- |
| `RecognizerContractTests` | 계약 2.7 필수 테스트 1~4번, 모드 짝 규칙, 대기 중 손가락 0개면 대기 모드 버림, 기한 정산 순서, 앞 프레임과 같은 timestamp 가 이어지는 프레임 |
| `OneFixGestureTests` | One-Fix Tap, 탭 대기 중 왼쪽 버튼만 억제, One-Fix One-Slide 불성립, Two-Slide |
| `TwoFixGestureTests` | Two-Fix Double-Tap 과 One-Slide |
| `MultiFingerTapAndClickTests` | Three/Four-Finger Tap, T/2 확인, Click 판정과 탭 억제 |
| `FilteringAndFalsePositiveTests` | 포인팅, 두 손가락 스크롤·탭, 손바닥, 옆 엄지, 두 번째 장치 |
| `SwipeAndPinchTests` | 세·네 손가락 스와이프 네 방향 성립, 짧은 이동·한 손가락 정지 불성립, 같은 방향 반복 막음·반대 방향 허용, 왼손 물리 방향, 사용 불가, 핀치 두 방향, 반대 종류만 반복, 작은·한쪽 핀치 불성립, `indexRingDistance` 비율, 같은 프레임 스와이프 우선 |
| `SequentialTouchTests` | 두 방향, 왼손, 느린 착지·오래 머묾 불성립, 한 프레임 간격 착지는 네 손가락 탭, 순서 불일치는 즉시 네 손가락 탭, 동시 착지·이동·도중 떼기 취소, 미룬 네 손가락 탭과의 양방향 취소, 사용 불가 순차 터치는 지연 없음 |
| `SideScrollTests` | 왼쪽·오른쪽, `.changed` 0.01초 간격과 짝, 데드존과 해제 뒤 유지, 사용 불가, 띠 밖 손가락, 구성 변경 중 유지와 끔, `reset`·셋째 손가락 종료, 창 이동 모드 진입 때 먼저 종료, 왼손 물리 가장자리, 스크롤 억제(방향, 세 손가락 연속 스크롤만, 기한 미정산) |
| `CharacterDrawingTests` | 39개 이상적 획, 잡음·크기·속도·위치, 원호로 그린 둥근 글자 12개, 헷갈리기 쉬운 쌍 27개, 짧은 꺾임, 낙서 거부, 이벤트 순서와 경로 좌표, 힌트(프레임·`advance`), 셋째 손가락·클릭 취소, 검증 전 클릭 통과, 구성 변경 규칙, 다시 켬 뒤 대기, 바인딩 없는 문자, 왼손, 시작 조건(간격·높이·버튼·설정·손바닥), 검증 실패, 계약 테스트 5번, 한 손가락 시작 조건과 취소 |
| `SystemGestureFalsePositiveTests` | 시스템 세·네 손가락 스와이프처럼 보이는 입력(동시·시차·한 프레임씩 착지)에서 스와이프 외 이벤트 없음, 네·다섯 손가락 핀치 무이벤트, 엄지와 세 손가락 오므리기·펼치기는 세로 스와이프만(시스템 충돌 안내 근거), 두 손가락 스크롤(가운데, 0.3 간격, 가장자리 근처, 시차)이 그리기·Side Scroll 이 아님 |
| `CharacterStrokeDrawing.swift` | 테스트 도구: 고정 시드 잡음 생성기(SplitMix64), 획 스타일, 표를 옮긴 이상적 획, 두 손가락·한 손가락 그리기 스크립트 |
| `RealUseFalsePositiveTests` | 검토: 포인팅 중 스침, 비대칭 스크롤, 두 손가락 핀치, 세 손가락 드래그, 손바닥, 손가락 하나씩 올리고 내림, 타이핑 중 스침, 제스처 연속 수행, 옆 엄지 떨림(Two-Fix·One-Fix·전환 탭), 두 장치 |
| `RecognizerInvariantTests` | 검토: 고정 시드 무작위 입력(제스처 조각 + 클릭·스크롤·구성 변경·`reset`·취소·`advance`)으로 짝 규칙, `nextDeadline` 이 마지막 시각보다 늦음, 직전 이하 `advance` 무변화, 이산 이벤트의 바인딩, 결정성 |
| `RecognizerPerformanceTests` | 검토: 손가락 5개 프레임 1만 개 처리 시간. debug 평균 0.8ms 미만 확인, 측정값 출력 |
