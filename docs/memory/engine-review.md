# GestureEngine 검토: 사양 대조와 결함 수정

작성일 2026-12-12. 엔진 1·2 구현을 작성 과정을 보지 않은 시점에서 사양과 대조한 결과다. 근거는 `docs/memory/jitouch-trackpad-spec.md`(이하 사양), `docs/memory/architecture.md`(이하 계약) 2·3·4절, `docs/memory/engine-design.md`(이하 설계)다. 기대 동작은 기존 테스트가 아니라 사양에서 직접 도출했다.

## 1. 요약

- 결함 4건을 찾아 4건 모두 고쳤다(9절). 코드 결함 3건, 문서 결함 1건이다.
  1. 다른 장치가 입력을 쥐고 있는 동안 닿은 두 번째 장치의 손가락을, 첫 장치가 손을 뗀 순간 "방금 닿은 손가락" 으로 넘겨받아 탭이 나왔다(예: Three-Finger Tap).
  2. One-Fix 탭 대기 중 클릭 억제가 오른쪽(보조) 클릭과 가운데 클릭까지 삼켰다. 사양 4절은 왼쪽 마우스 다운만 삼킨다.
  3. 옆 엄지 필터 판정이 경계에서 프레임마다 바뀌면(떨림), 떼거나 닿지 않은 손가락이 탭으로 세어졌다. 떨림만으로 Two-Fix Index-Double-Tap(기본 Refresh)이 0.16초에 5번 나왔고, One-Fix Tap 과 Move / Resize 전환도 같은 원인으로 나올 수 있었다.
  4. 설계 10.1절이 "클릭 경로(`buttonDown`)에서는 문자 판정을 하지 않는다" 고 적었지만, 힌트 기한이 지난 뒤 온 클릭은 기한 정산에서 판정을 돌린다.
- 판단이 필요해 고치지 않은 것 8건은 10절에 적었다.
- 코드 정리 4건(11절). 동작은 바꾸지 않았다.
- 테스트 23개를 더했다(엔진 140 → 163). 무작위 불변식 테스트, 실사용 오인식 테스트, 성능 측정 테스트를 포함한다.

## 2. 방법

1. 사양 2~6절의 조건을 항목별로 옮기고 구현 코드의 조건을 나란히 적었다(3~6절).
2. 계약 2.3·2.4·2.7 의 의무를 테스트와 코드로 확인했다(7절).
3. 실제 사용처럼 보이는 입력으로 오인식을 찾는 테스트를 먼저 써서 돌렸다(8절). 실패한 입력은 원인을 찾아 고쳤다. 사양이 허용하는 결과는 고치지 않고 10절에 위험으로 적었다.
4. 각 수정을 스크래치 사본에서 하나씩 되돌려 회귀 테스트가 실패하는지 확인했다(12절).

판정 표기: `일치` 는 사양과 같다. `해석` 은 사양이 정하지 않았거나 모호해서 구현이 정한 것이고 설계 9절에 근거가 있다. `결함` 은 이번에 고친 것이다.

## 3. 대조표: 공통 처리 (사양 2절)

| 항목 | 사양 | 구현 | 판정 |
| --- | --- | --- | --- |
| 손가락 수 | 상태 3·4·5(MakeTouch, Touching, BreakTouch) | `TouchPhase.isInContact` 접촉만 남김 | 일치 |
| 문자 인식 순서와 입력 | 다른 판정보다 먼저, 필터 전 원시 손가락, 두 손가락 방식 먼저 | `unfilteredFingers` 로 두 손가락 시작을 먼저, 한 손가락 시작을 나중에 판정 | 일치. 다만 창 이동 모드 중에는 그리기를 판정하지 않는다(해석, 10절 8번) |
| 비접촉 제거 | 접촉 세 상태만 남김 | 같음 | 일치 |
| 옆 엄지 | 손가락 2개 이상, 바깥 가장자리 10% 안(오른손 x < 0.1, 왼손 x > 0.9)에 정확히 1개, 최근접 손가락과 x 거리 0.25 이상이면 무시 | 반전 좌표에서 x < 0.1, 매 프레임 다시 판정 | 일치. 매 프레임 판정이라 경계에서 떨린다. 필터는 사양대로 두고 탭 판정이 실제 착지·떼기만 세도록 고쳤다(결함 3) |
| 아래 엄지·손바닥 | 기록 없음일 때 y < 0.1 또는 장축-단축 ≥ 5.5 인 손가락이 정확히 1개이고 나머지 최저 y 보다 0.4 이상 아래면 기록, 뗄 때까지 무시, 0개에서 지움 | 같음(손가락 2개 이상일 때) | 일치 |
| 왼손 반전 | 필터 뒤 x 를 1 - x | 필터 전에 반전하고 엄지 조건을 반전 좌표로 씀 | 일치(결과 같음) |
| 모드 중 | 창 이동 모드가 활성이면 다른 제스처 없음 | 모드 대기·활성 중에는 모드만 판정 | 일치 |
| 그리기 중 | Two-Fix 더블 탭만 평가 | 같음. 지금 계열 조건으로는 도달할 입력이 없다(QA 부채) | 일치 |
| 여러 장치 | 같은 콜백과 전역 상태 머신 하나 | 손가락이 먼저 닿은 장치가 소유. 소유 중 다른 장치에서 시작된 터치는 그 장치가 빈 프레임을 보낼 때까지 무시 | 해석(엔진 1 장치 소유). 결함 1 수정 |
| Sensitivity | 새 손가락 최소 접촉 크기 = 값 / 10. One-Fix 탭, 한 손가락 그리기 | 그 손가락의 최대 크기 > `sensitivity × 0.1` | 일치(최대 크기는 해석) |
| `charRegIndexRingDistance` | Two-Fix One-Slide 이동 문턱 ×(값 / 0.33), 핀치 문턱, 문자 인식 켬일 때 One-Fix 탭 x 간격 상한 | 같음. 핀치 문턱은 0.455 × 값 | 일치(핀치 식은 해석, 설계 9.2) |

## 4. 대조표: 트랙패드 제스처 32개

T 는 `tapDuration`, "정지" 는 0.032(제곱 0.001) 미만 이동이다.

| # | 제스처 | 사양 조건 | 구현 조건 | 판정 |
| --- | --- | --- | --- | --- |
| 1, 2 | One-Fix Left-Tap, One-Fix Right-Tap | 첫 손가락 착지 뒤 0.06초 이상, 정확히 2개가 되는 순간 거리 < 0.387, 문자 인식 켬이면 x 간격 ≤ IRD, 새 손가락 크기 > S/10, 두 손가락 정지, 1개로 줄고 남은 것이 고정 손가락이며 둘째 착지부터 T 이내, x+y 가 작으면 Left, 왼손은 반전 | 같음. 둘째 손가락 착지 시각 - 고정 손가락 착지 시각 ≥ 0.06. 1개로 준 프레임이 실제 떼기여야 함 | 일치. 실제 떼기 조건은 결함 3 수정 |
| 3 | One-Fix One-Slide | 1개에서 2개가 되는 순간 거리 ≤ 0.447, 3개면 취소, x+y 최소가 고정, 둘째 착지부터 2T 이내, 고정 손가락 0.01 이상 이동이나 물리 왼쪽 버튼이면 취소, 슬라이드 손가락이 고정보다 오른쪽이고 0.110 이상 이동, 이동 방향과 고정→슬라이드 방향의 코사인 절댓값 > 0.8 이면 불인정, 아래 Move 위 Resize, 바인딩이 있어야 진입 | 같음. 오른쪽 여부는 시작 위치, 코사인은 이동이 0.110 에 처음 닿은 프레임에서 한 번 판정, 버튼은 왼쪽·오른쪽 구분 없음 | 일치(세 점은 해석) |
| 4, 5 | One-Fix Two-Slide-Up, -Down | 필터 후 정확히 3개(4개면 없음), x+y 최소 고정, 고정과 나머지 평균 x 차 ≥ 0.35 면 T 대기 후 4개로 재초기화되지 않으면 ≤1 개까지 비활성, 4개일 때 차 ≥ 0.45 면 비활성, 고정 0.032 이상 이동이면 비활성, 나머지 평균 0.134 이상과 각각 0.1 이상 이동이면 발동, 평균 y 증가 Up, 한 번 발동 후 ≤1 개까지 재발동 없음 | 같음 | 일치 |
| 6, 7 | One-Fix-Press Two-Slide-Up, -Down | 위 조건 + 발동 순간 물리 왼쪽 버튼 눌림. 액션 뒤 버튼 업 합성(시스템) | 발동 순간 버튼(왼쪽·오른쪽 구분 없음)이 눌려 있으면 Press 이름 | 일치(버튼 구분은 해석) |
| 8~10 | Two-Fix Index-, Middle-, Ring-Double-Tap | 두 손가락 위에서 셋째 착지, 세 손가락 크기 > 0.15, x+y 순으로 Index·Middle·Ring, 셋째가 떨어져 2개 → 다시 3개 → 다시 2개, 단계 사이 T 이내, 다시 3개일 때 모든 손가락이 처음 위치 중 하나와 0.032 이내, 사라진 손가락 위치로 이름, ≤1 개나 ≥4 개면 취소 | 같음. 크기는 두 번의 뗌 직전 프레임의 최대 크기. 착지 두 번과 떼기 두 번이 모두 실제 접촉 변화여야 함 | 일치(크기 시점은 해석). 실제 접촉 조건은 결함 3 수정 |
| 11~14 | Two-Fix One-Slide-Up, -Down, -Left, -Right | 두 손가락 간격 < 0.316, 정확히 3개가 되면 시작, 나머지 두 손가락 정지, x+y 최소가 슬라이드, 0.032 이상 움직이면 추적, 멈춤(프레임 간 이동 거의 0)이나 뗌에서 x ≥ 0.07 또는 y ≥ 0.08(×IRD/0.33)이면 발동, 큰 축 부호로 방향, 발동 위치를 새 기준으로 반복 | 같음. 멈춤 = 프레임 간 이동 < 0.002, 왼손은 물리 좌우 | 일치(멈춤 수치와 왼손 방향은 해석) |
| 15 | Three-Finger Tap | 거의 동시에 3개 닿고 T 이내 떨어짐, 정지, 한 번이라도 4개 이상이면 취소, ≤1 개가 될 때 발동, 물리 클릭이 있었으면 없음 | 참여 손가락 중 가장 이른 착지부터 T 이내 ≤1 개, 정지, 4개면 취소, 같은 터치 세션에 다른 제스처·클릭이 있으면 없음 | 일치(시간 기준과 세션 억제는 해석) |
| 16 | Three-Finger Click | 3개 닿은 채 물리 클릭, 변환은 액션에 따름 | `buttonDown` 때 마지막 프레임의 필터 후 손가락이 3개면 `clickGesture`, 바인딩 무관 | 일치. 변환은 시스템 |
| 17, 18 | Three-Finger Pinch-In, -Out | 3개 닿는 순간 위치 기준, 가장 왼쪽·오른쪽 추적, 두 이동 벡터 코사인 < 0.1, 왼쪽 이동 > 0.0707, 오른쪽 > 0.0548, 거리 제곱 변화 > 0.455 ×(IRD/0.33) "기본 약 0.15", 늘면 Out, 발동 후 기준 갱신, 같은 종류 연속 없음, 스와이프가 맞으면 건너뜀 | 같음. 문턱은 0.455 × IRD(기본 0.150), 같은 프레임 스와이프 우선 | 일치(문턱 식은 해석) |
| 19~22 | Three-Swipe-Up, -Down, -Left, -Right | 세 손가락 모두 세로 0.08 이상, 합 > 0.35(위)·< -0.35(아래). 가로 모두 0.06 이상, 합 ±0.30. 발동 후 기준 갱신, 같은 방향 반복 없음, Safari·Firefox 에서 좌우 없음, 스와이프 중 스크롤 억제 | 같음. 두 축이 함께 맞으면 문턱 대비 큰 축, 반복 막음은 직전 방향만, 왼손은 물리 방향, Safari·Firefox 는 시스템이 `availableGestures` 에서 뺌 | 일치(세 점은 해석) |
| 23 | Four-Finger Tap | 동시 4개, T 이내 떨어짐, 정지, 5개 이상 취소, ≤1 개에서 발동, 물리 클릭이면 없음, 순차 터치 가능성이 있으면 T/2 확인 뒤 발동 | 같음. T/2 지연은 착지 순서가 순차 터치 방향이고 그 제스처가 바인딩되어 있을 때만 | 일치(지연 조건은 해석) |
| 24 | Four-Finger Click | 4개 닿은 채 물리 클릭 | 필터 후 4개면 `clickGesture` | 일치 |
| 25~28 | Four-Swipe-Up, -Down, -Left, -Right | 모든 손가락 세로 0.08 이상, 합 ±0.46. 가로 0.07 이상, 합 ±0.40. 기준 갱신, 같은 방향 반복 없음 | 같음 | 일치 |
| 29, 30 | Pinky-To-Index, Index-To-Pinky | 1개에서 시작, 한 개씩만 늘고 직전 착지부터 T 이내, 추가마다 평균 x+y 가 한 방향으로 이동, 4개 뒤 평균 0.1 이상 이동이면 취소, 마지막 착지 뒤 T 안에 0개면 발동, 도중 감소면 취소, 발동하면 Four-Finger Tap 없음 | 같음. 착지 간격 하한 0.015초 추가, 평균은 착지 위치, 4개 뒤에는 떼는 순서 자유 | 일치(하한은 추정, 나머지는 해석) |
| 31, 32 | Left-Side Scroll, Right-Side Scroll | 두 손가락이 물리 x < 0.08 또는 > 0.92 에 닿으면 시작, 바인딩이 Auto Scroll 이어야 함, 평균 y 기준 | 손가락 수가 2로 오른 프레임에 두 손가락 모두 띠 안, 떼는 중 아님, 바인딩 있음 | 일치 |

## 5. 대조표: 문자 제스처 (사양 6절)

| 항목 | 사양 | 구현 | 판정 |
| --- | --- | --- | --- |
| 켜기 | 전체와 트랙패드 문자 인식이 켜져 있어야 함. 방식별 켜기 | `isEnabled`, `characterRecognition.isEnabled`, 방식별 설정 | 일치 |
| 두 손가락 시작 | 정확히 2개, IRD < x 간격 < 0.65, y 간격 < 0.6, 두 손가락 y > 0.14, 버튼 안 눌림, 손바닥 쌍 아님, 직전 2개 미만 | 같음. 손바닥 쌍 = 두 장축 ≥ 11 이고 각도 차 ≥ 30° | 일치(각도 수치는 추정) |
| 두 손가락 진행·검증 | 중점이 0.0141 넘게 움직이면 구간, 구간 5개에서 각 손가락 0.0548 이상 이동과 거리 제곱 변화 < 0.13 이면 확정 | 같음. 확정 때 `.began(.twoFinger, path:)` | 일치 |
| 두 손가락 종료·취소 | 2개가 아니게 되면 종료, 3개로 늘면 결과 없음, 확정 전 수 변화·클릭·점수 -5 미만이면 취소 | 줄면 `.ended(판정)`, 늘면 `.cancelled`, 확정 전에는 조용히 버림 | 일치(늘어난 모든 경우 취소, 점수 취소 대신 문턱은 해석) |
| 한 손가락 시작 | 한 손가락 위에 IRD < x 간격 < 0.65, y 간격 < 0.5 에 둘째 착지(크기 S/10), 버튼 안 눌림, 둘 다 정지, 하나가 떨어져 1개, 둘째 착지부터 T 이내 | 같음. 성립 프레임에 `.began(.oneFinger, path: [])` 와 시작점 `.extended` | 일치 |
| 한 손가락 종료 | 0개면 확정, 다른 수면 취소 | 같음 | 일치 |
| 힌트 | 입력이 0.3초 멈추면 후보(또는 `?`), 움직이면 지움 | 마지막 이동 + 0.3초 기한으로 `.hinted`, 이동 때 `.hintCleared`. 점이 2개 이상일 때만 | 일치 |
| 지원 문자 | 39개(I 제외 25 + 방향 14) | `CharacterGesture` 39개, 템플릿 39개 | 일치 |
| 판정 방식 | 순서 있는 방향 템플릿, 다른 알고리즘 허용 | 종횡비 보정, 33점 재표본, DTW(대역 8), 문턱 0.32 | 해석(사양 6.4 가 허용) |
| 확정 추가 규칙 | D/P, N, Y, O/G 끝점 비율, 납작·홀쭉 경로 제외, B 뒤 H·Y 뒤 J 건너뜀 | 넣지 않음. 위치 항이 같은 구분을 한다 | 해석(설계 10.1) |
| 액션 대상 | 최전면 앱, 창 활성화 없음 | 시스템 | 시스템 |
| 바인딩 없음 | 규칙 없음 | `.ended(문자)` 만 내고 `.discrete` 생략 | 해석 |

## 6. 대조표: 연속 동작, 클릭 억제, 설정

### 6.1 Move / Resize (사양 5.1)

| 항목 | 사양 | 구현 | 판정 |
| --- | --- | --- | --- |
| 시작 | One-Fix One-Slide 성립, 아래 Move 위 Resize | 같음. 진입 프레임에 자동 스크롤이 있으면 먼저 `.ended` | 일치 |
| 대상 창 결정 | 모드 전환 직후 손가락이 하나만 남은 첫 프레임 | `.began` 을 그 프레임에. 그 전에 손가락이 0개가 되면(두 손가락을 함께 뗌) 대기 모드를 조용히 버림 | 일치. 함께 뗀 경우는 10절 4번(3단계에서 반영) |
| 전환 | 두 손가락이 닿고(크기 ≥ 0.1) T 이내 떨어지며 각각 정지면 전환, 3개 이상·시간 초과·이동이면 1개로 돌아올 때까지 대기 | 같음. 착지와 떼기가 실제 접촉 변화여야 함 | 일치. 실제 접촉 조건은 결함 3 수정 |
| 종료 | 한 손가락 제자리 탭, 물리 클릭, 같은 슬라이드(방향 무관), 크기 조절 실패 | 0 → 1 로 닿은 손가락의 정지 탭, `buttonDown` 의 `.suppress` + `.ended`, 슬라이드, `cancelWindowManipulation` | 일치 |
| 다른 제스처 | 모드 중 모두 끔 | 같음. 종료 뒤 모든 손가락을 뗄 때까지 판정 안 함 | 일치(종료 뒤 대기는 엔진 안전 장치) |

### 6.2 Auto Scroll (사양 3.6)

| 항목 | 사양 | 구현 | 판정 |
| --- | --- | --- | --- |
| 진행 | 10ms 이상 간격, 400 × (평균 y - 기준)³, 처음 0.1 미만은 0, 한 번 넘으면 데드존 없음 | 같음. 값은 한 번 post 할 양, 양수가 콘텐츠 위쪽 | 일치 |
| 종료 | 손가락이 2개가 아니면 | 같음. 구성 끔, `reset`, 창 이동 진입에서도 | 일치 |
| 스크롤 억제 | 자동 스크롤과 반대이거나 0 인 실제 스크롤 삼킴 | `verticalDelta × 현재 값 > 0` 만 통과 | 일치 |
| 좌우 | 물리 가장자리 | 반전을 되돌린 표면 좌표 | 일치 |

### 6.3 클릭 억제 (사양 4절, 계약 2.4)

| 항목 | 사양 | 구현 | 판정 |
| --- | --- | --- | --- |
| One-Fix 탭 클릭 억제 | 두 손가락이 가까운 동안과 그 뒤 0.05초의 왼쪽 마우스 다운. 포크 방식은 탭이 대기 중이거나 방금 발동했을 때만 | 왼쪽 버튼이고, One-Fix Left/Right-Tap 중 하나가 바인딩되어 있고, 후보가 대기 중(둘째 착지부터 T 이내)이거나 발동 뒤 0.05초 이내면 `.suppress` | 일치. 왼쪽 버튼 조건은 결함 2 수정 |
| 그리기 중 클릭 | 그리기 취소, 클릭 삼킴 | 보이는 그리기면 `.suppress` + `.cancelled`. 확정 전 후보는 조용히 버리고 클릭은 다음 규칙대로 | 일치(확정 전 처리는 해석) |
| Three/Four-Finger Click | 3.4 변환 규칙, 같은 순간의 탭 억제 | `clickGesture` 보고, 같은 터치 세션 탭 억제 | 일치 |
| 모드 중 클릭 | 모드 종료 요청, 클릭 삼킴 | 활성이면 `.suppress` + `.ended`, 대기면 `.suppress` 만(짝 규칙) | 일치 |
| 가운데 클릭 변환 중 스크롤 | 삼킴 | 시스템(계약 2.4) | 시스템 |
| 세 손가락 스와이프 중 스크롤 | 삼킴(포크) | 연속 스크롤이고, 마지막 프레임 필터 후 3개이고, Three-Swipe 중 하나라도 바인딩되어 있으면 `.suppress` | 해석(설계 9.2). 연속 스크롤 조건은 3단계에서 추가(10절 7번) |

### 6.4 설정 파라미터 (사양 8.1, 계약 2.6)

| 설정 | 사양 쓰임 | 구현 쓰임 | 판정 |
| --- | --- | --- | --- |
| `tapDuration` (ClickSpeed) | 모든 탭류 시간 창, One-Fix One-Slide 2T, Four-Finger Tap T/2 | `GestureThresholds.tapDuration`, `oneFixSlideDuration`, `fourFingerTapConfirmationDelay` | 일치 |
| `sensitivity` | 새 손가락 최소 크기 S/10 | `minimumNewContactSize` (One-Fix Tap, 한 손가락 그리기) | 일치 |
| `handedness` | x 반전, One-Fix 좌우 판정 반전 | 반전 후 필터, 스와이프·Two-Fix One-Slide·Side Scroll 은 물리 방향, 그리기 경로는 표면 좌표 | 일치(물리 방향 계열은 해석) |
| `indexRingDistance` | 3절 공통 행 참고 | 같음 | 일치 |
| `isEnabled` (= enAll && enTPAll) | 끄면 진행 중인 제스처 초기화 | `configure` 에서 종료 이벤트, 계열·기한 초기화. 다시 켜면 손가락을 뗄 때까지 대기 | 일치 |
| `characterRecognition` | `enCharRegTP`, `enOneDrawing`, `enTwoDrawing` | 시작 조건과 진행 중 그리기 취소(계약 2.7) | 일치 |
| `showsStrokes` | 포크의 획 표시 옵션 | 엔진은 쓰지 않음(표시는 UI) | 일치 |
| `availableGestures` | 앱별 바인딩 | 연속 제스처는 진입만 막고, 이산 제스처는 바인딩된 것만 냄 | 일치(계약 2.7) |

## 7. 계약 준수 (계약 2.3, 2.4, 2.7)

| 항목 | 확인 방법 | 결과 |
| --- | --- | --- |
| 필수 테스트 1~4번 | `RecognizerContractTests` 의 `testButtonDownAtLastFrameTimestampEndsWindowManipulation`, `testAdvanceNotLaterThanLatestTimestampChangesNothing`, `testClickBeforeFirstSingleFingerFrameDropsPendingWindowManipulationSilently`, `testConfigureKeepsWindowManipulationUntilRecognitionIsDisabled` 의 기대값을 계약 문장과 대조 | 충족 |
| 필수 테스트 5번 | `CharacterDrawingTests.testOneFingerDrawingBeginsWhenTheSecondFingerLifts` | 충족 |
| 짝 규칙 | `RecognizerInvariantTests` 가 무작위 입력(시드 24개, 시드마다 제스처 조각 30개와 무작위 클릭·스크롤·구성 변경·`reset`·`cancelWindowManipulation`·`advance`)에서 `.began` 없는 중간·종료 이벤트, 두 번 시작, 끔·`reset`·클릭 뒤 남은 연속 제스처가 없는지 확인. 세 연속 제스처가 모두 한 번 이상 시작되는지도 확인 | 위반 0 |
| 타임스탬프 | 같은 값 연속 프레임(`testFramesRepeatingThePreviousTimestampAreProcessedNormally`), 마지막 프레임과 같은 시각의 클릭(필수 1번), 직전 이하 `advance` 무변화(필수 2번과 무작위 테스트의 5% 확률 검사), `nextDeadline` 이 항상 마지막 시각보다 늦음(무작위 테스트의 매 호출 검사) | 충족. `assessScroll` 은 기한을 정산하지 않는다(엔진 1 의 계약 문구 정정 요청 그대로) |
| `configure` | 모드·자동 스크롤·그리기 유지와 종료 조건: 기존 테스트(`testConfigureKeepsWindowManipulationUntilRecognitionIsDisabled`, `testAutoScrollSurvivesAvailabilityChangeUntilDisabled`, `testConfigureEndsDrawingOnlyWhenRecognitionOrItsMethodTurnsOff`)와 무작위 테스트의 끔 검사 | 충족 |
| 결정성 | `testSameInputProducesSameOutput`: 같은 입력을 두 인식기에 넣어 이벤트, 클릭 판정, 스크롤 판정, `nextDeadline` 의 전체 기록이 같은지. 코드에 시계·난수·I/O·잠금 없음(grep). 결과에 영향을 주는 컬렉션 순회는 배열 순서이고, 사전·집합 순회는 불리언 판정과 두 점 평균에만 쓰인다 | 충족 |
| 값 타입·Sendable | 모든 상태가 `struct`·`enum` 이고 `Sendable`. `@unchecked Sendable`, `nonisolated(unsafe)` 없음(grep). 엄격 빌드 경고 0 | 충족 |
| 이산 이벤트 | 무작위 테스트가 `.discrete` 마다 그 시점 `availableGestures` 에 있는지, Three/Four-Finger Click 이 이벤트로 나오지 않는지, `.discrete(.character(x))` 앞에 `.ended(x)` 가 있는지 확인 | 충족 |

## 8. 실사용 오인식 탐색 (`RealUseFalsePositiveTests`)

기본 구성과 문자 인식(두 방식 모두) 켬 구성 둘 다로 돌렸다.

| 입력 | 기대 | 결과 |
| --- | --- | --- |
| 포인팅 중 다른 손가락이 가볍게 또는 단단히 스침 | 이벤트 없음 | 통과 |
| 가만히 둔 손가락 옆을 가볍게(크기 0.3) 스침 | 이벤트 없음(Sensitivity) | 통과 |
| 비대칭 두 손가락 스크롤(동시·한 프레임 차 착지) | 이벤트 없음 | 통과 |
| 두 손가락 핀치 줌(벌림, 오므림, 엄지·검지 대각, 한 손가락 고정) | 이벤트 없음 | 통과 |
| 세 손가락 드래그(한 프레임씩 착지, 꺾이는 경로, 멈춤) | 스와이프 바인딩이 없으면 없음, 있으면 스와이프만 | 통과 |
| 손바닥을 얹은 채 포인팅과 한 손가락 탭 | 이벤트 없음 | 통과 |
| 손가락을 0.3초 간격으로 하나씩 올리고 내림(2개, 4개) | 이벤트 없음 | 통과 |
| 타이핑 중 양쪽 손바닥이 아래 가장자리를 스침(4번 반복) | 이벤트 없음 | 통과 |
| 7개 제스처를 쉬지 않고 이어서(One-Fix Tap, Three-Finger Tap, Three-Swipe, Two-Fix Double-Tap, Four-Finger Tap, Four-Swipe, Two-Fix One-Slide) | 각 한 번씩 순서대로 | 통과 |
| 옆 엄지가 x = 0.1 경계에서 떨림(두 손가락을 올린 채) | 이벤트 없음 | 실패 → 결함 3 수정 후 통과 |
| 옆 엄지가 막 닿은 뒤 떨림(한 손가락을 올린 채) | 이벤트 없음 | 수정 전 One-Fix Left-Tap → 수정 후 통과 |
| Two-Fix Double-Tap 네 단계 중 하나만 떨림으로 바꿈 | 이벤트 없음(실제 탭 네 단계는 발동) | 수정 후 통과 |
| Move / Resize 중 떨림으로 전환 탭 흉내 | 전환 없음(실제 탭은 전환) | 수정 후 통과 |
| 걸러진 옆 엄지를 둔 채 실제 Two-Fix Double-Tap | 발동 | 통과 |
| 두 번째 장치에 세 손가락을 올려 둔 채 첫 장치에서 포인팅, 첫 장치를 뗀 뒤 두 번째 장치를 뗌 | 이벤트 없음 | 실패(Three-Finger Tap) → 결함 1 수정 후 통과 |
| 두 번째 장치가 자기 터치를 끝낸 뒤 그 장치에서 세 손가락 탭 | 발동 | 통과 |
| 두 장치에서 번갈아 온 프레임으로 포인팅과 One-Fix 탭 동작 | 소유 장치 기준으로만 판정, 이벤트 없음 | 통과 |

탐색 중 확인했지만 사양이 허용해서 고치지 않은 결과는 10절에 있다(엄지·세 손가락 오므리기, 보조 클릭과 One-Fix Tap 동시 발생).

## 9. 결함과 조치

### 결함 1. 두 번째 장치의 진행 중 터치를 넘겨받음

- 증상: 장치 A 로 포인팅하는 동안 장치 B 에 세 손가락이 올라가 있었다. A 를 뗀 뒤 B 의 세 손가락을 0.25초 안에 떼면 Three-Finger Tap 이 나왔다.
- 원인: 소유 장치가 빈 프레임을 보내면 소유가 풀리고, 다음 B 프레임의 손가락이 그 순간 착지한 새 손가락으로 추적되었다. 착지 시각이 넘겨받은 시각이라 탭 시간 조건이 맞는다.
- 수정: `TouchPreprocessor` 가 다른 장치 소유 중에 접촉이 있는 프레임을 보낸 장치를 기록하고, 그 장치가 접촉 없는 프레임을 보낼 때까지 무시한다. `reset()` 은 이 기록도 지운다.
- 회귀 테스트: `testFingersRestingOnSecondDeviceAreIgnoredAfterFirstDeviceReleases`, `testSecondDeviceIsUsableAfterItsOwnTouchEnds`, `testInterleavedPointingOnTwoDevicesEmitsNothing`.

### 결함 2. One-Fix 탭 대기 중 오른쪽·가운데 클릭까지 삼킴

- 증상: 검지를 올려 둔 채 중지를 대고 두 손가락으로 누르는 보조 클릭(오른쪽 클릭)이 삼켜졌다. 이어서 중지를 T 안에 떼면 One-Fix Right-Tap(기본 Next Tab)도 나왔다.
- 원인: `buttonDown` 이 버튼 종류를 보지 않았다. 사양 4절은 "왼쪽 마우스 다운을 삼킨다" 고 적는다. 탭투클릭이 만드는 클릭이 왼쪽 클릭이기 때문이다.
- 수정: One-Fix 탭의 클릭 억제는 `MouseButton.left` 에만 적용한다.
- 회귀 테스트: `OneFixGestureTests.testOnlyLeftButtonIsClaimedWhileTapIsPending`.
- 남은 점: 오른쪽 클릭은 통과하지만 One-Fix Tap 도 함께 발동할 수 있다(10절 1번).

### 결함 3. 필터 떨림을 탭으로 셈

- 증상: 두 손가락을 올리고 엄지가 x = 0.1 근처(±0.0005)에 있으면 Two-Fix Index-Double-Tap 이 0.16초 동안 5번 나왔다(기본 바인딩 Refresh). 막 닿은 옆 엄지가 떨리면 One-Fix Left-Tap(기본 Previous Tab)이, Move / Resize 중이면 전환 이벤트가 나올 수 있었다.
- 원인: 옆 엄지 필터는 사양대로 매 프레임 다시 판정한다. 엄지가 경계에 있으면 필터 후 손가락 수가 프레임마다 2와 3 사이를 오간다. 탭 판정은 손가락 수 변화를 착지와 떼기로 보았다. Three/Four-Finger Tap 과 One-Fix Tap 의 시간 조건은 착지 시각을 쓰므로 오래 놓인 엄지에는 걸리지 않지만, Two-Fix 단계와 전환 탭은 변화가 일어난 프레임 시각을 쓴다.
- 수정: `RecognitionContext` 에 `hasLandedFinger`(필터 후 손가락 중 직전 프레임의 필터 전 손가락에 없던 것이 있음)와 `hasLiftedFinger`(직전 필터 후 손가락 중 이번 필터 전 손가락에 없는 것이 있음)를 두었다. One-Fix Tap 의 발동, Two-Fix Double-Tap 의 착지 두 번과 떼기 두 번, Move / Resize 전환 탭의 시작과 끝은 이 조건이 맞을 때만 진행한다. 필터 규칙은 바꾸지 않았다. 실제 탭은 항상 실제 착지·떼기를 거치므로 정상 입력의 결과는 같다.
- 회귀 테스트: `testSideThumbFlickerNextToRestingFingersIsNotADoubleTap`, `testEveryStepOfTwoFixDoubleTapMustBeARealTouch`, `testSideThumbFlickerRightAfterLandingIsNotAOneFixTap`, `testWindowManipulationToggleTapMustBeARealTouch`, `testRealDoubleTapStillWorksBesideAFilteredSideThumb`.

### 결함 4. 설계 문서의 클릭 경로 판정 서술

- 내용: 설계 10.1절은 `buttonDown` 에서 문자 판정을 하지 않는다고 적었다. 실제로는 힌트 기한이 클릭 시각 이하이면 정산 과정에서 판정이 돌고 `[.hinted(x), .cancelled]` 가 나간다(release 0.09ms 수준).
- 수정: 설계 10.1절 문장을 고쳤다. 코드는 그대로다.

## 10. 판단이 필요해 고치지 않은 것

3단계 통합에서 메인이 정한 처리: 3번은 시스템 충돌 안내에 넣었고, 4번과 7번은 제안대로 반영했다(회귀 테스트 `RecognizerContractTests.testLiftingAllFingersBeforeFirstSingleFingerFrameDropsPendingWindowManipulation`, `SideScrollTests.testScrollDuringThreeFingerContactIsSuppressedOnlyWhenSwipesAreAvailable`, `SystemGestureFalsePositiveTests.testThumbAndThreeFingerPinchEmitsOnlyVerticalSwipes`, 앱의 `SystemGestureConflictTests`). 1·2·5·6번과 두 손가락 그리기 중 스크롤 억제, 커서 숨김 방식은 실기 확인 뒤 정한다.

1. 물리 클릭이 있었던 One-Fix Tap. 사양은 Three/Four-Finger Tap 에만 "물리 클릭이면 탭 아님" 을 둔다. 지금은 대기 중 왼쪽 클릭은 삼키고 탭은 발동하며, 오른쪽 클릭은 통과하고 탭도 발동할 수 있다. 탭투클릭 이벤트가 손가락을 뗀 뒤에 온다면, 대기 중(둘째 손가락이 아직 닿아 있음)의 클릭은 물리 클릭이므로 탭을 취소하는 편이 맞다. 실기에서 탭투클릭 도착 시점을 확인한 뒤 결정한다.
2. 옆 엄지 필터의 매 프레임 판정. 탭 판정은 막았지만 떨림 동안 세 손가락 계열의 기준이 다시 잡혀 같은 방향 스와이프가 한 터치에서 다시 나오거나 손가락 수 조건 계열이 켜졌다 꺼질 수 있다. 아래 엄지처럼 "한 번 엄지로 본 손가락은 뗄 때까지 유지" 하거나 이력(경계 폭)을 두는 방법이 있다. 사양은 아래 엄지만 유지를 명시하므로 바꾸지 않았다.
3. 엄지와 세 손가락 오므리기(시스템 Launchpad·데스크탑 보기 제스처). 엄지가 나머지보다 0.4 이상 아래에 있으면 사양대로 걸러지고, 세 손가락이 함께 아래로 움직여 Three-Swipe-Down 이 나온다(탐색에서 확인). 시스템 충돌 안내에 이 제스처를 넣을지 시스템 트랙이 결정한다.
4. 진입 슬라이드 뒤 두 손가락을 함께 떼면 창 이동 모드가 대기로 남는다. 다음에 손가락이 하나만 남는 프레임(다음 터치일 수 있음)에서 `.began` 이 나오고, 그 사이 다른 제스처는 모두 막힌다. 사양 5.1 의 "모드 전환 직후 손가락이 하나만 남은 첫 프레임" 이 같은 터치에 한정되는지 모호하다. 제안: 대기 중 손가락이 0개가 되면 대기 모드를 조용히 버린다.
5. `reset()` 직후 이미 닿아 있던 손가락은 새 착지로 추적된다. 그 손가락들을 T 안에 떼면 탭이 나올 수 있다. 실기에서 상태 값(`makeTouch` 가 첫 프레임에 오는지)을 확인한 뒤 "첫 프레임이 `makeTouch` 없이 시작한 장치는 빈 프레임까지 무시" 를 넣을 수 있다. 상태 값 순서가 미검증이라(플랫폼 노트 미검증 1번) 지금 넣으면 모든 터치를 막을 위험이 있다.
6. 클릭 출처. 엔진은 트랙패드 클릭과 외장 마우스 클릭, 시스템 세 손가락 드래그가 만드는 마우스 다운을 구별하지 못한다. 세 손가락을 트랙패드에 올린 채 외장 마우스를 누르거나 세 손가락 드래그를 시작하면 `clickGesture = .threeFingerClick` 이 보고된다. 이벤트 출처로 거를 수 있는 것은 시스템 트랙이다.
7. `assessScroll` 의 세 손가락 규칙은 `ScrollSample.isContinuous` 를 보지 않는다. 세 손가락을 올린 채 외장 마우스 휠을 굴리면 억제된다. 사양은 "시스템이 만드는 실제 스크롤" 이라고만 적었다. 연속 스크롤만 억제하는 방안이 있다.
8. 창 이동 모드 중에는 문자 그리기를 판정하지 않는다. 사양 2절은 문자 인식을 모드 판정보다 먼저 돌린다고 적었지만, 5.1 은 모드 중 다른 트랙패드 제스처를 모두 끈다. 엔진 1·2 설계를 유지했다.

엔진 2 가 남긴 결정 요청(두 손가락 그리기 중 시스템 두 손가락 스크롤 억제 여부)과 위험(넓은 두 손가락 스크롤이 그리기로 검증됨, 낙서의 약 10% 가 글자로 인식됨)은 그대로다.

## 11. 코드 정리 (동작 변화 없음)

- `RecognitionContext.isCharacterRecognitionEnabled` 를 지웠다. 한 곳에서만 쓰는 전달용 속성이었다.
- `WindowManipulationMode.toggled` 확장을 지우고 쓰는 곳 한 곳에서 직접 바꾼다.
- 왼손일 때 x 이동 부호를 되돌리는 식이 Two-Fix One-Slide 와 스와이프 두 곳에 중복되어 `RecognitionContext.physicalTravel(_:)` 로 모았다(돌연변이 검사로 두 곳의 왼손 테스트가 함께 잡히는 것을 확인).
- `TouchFrameScript` 문서 주석의 기호 링크가 바뀐 시그니처를 가리키도록 고쳤다.
- 주석, `public` 범위(공개 타입은 `TrackpadGestureRecognizer`, `InertGestureRecognizer`, `TouchFrameScript` 뿐), 금지 구문, 쓰이지 않는 임계값을 grep 으로 확인했고 그 밖의 위반은 없었다.

## 12. 검증 기록

- `swift test --package-path Packages/GestureKit --scratch-path <scratch>/spm-engine`: GestureEngineTests 163개, GestureCoreTests 18개, 실패 0.
- `swift build --package-path Packages/GestureKit --scratch-path <scratch>/spm-engine-strict --build-tests -Xswiftc -warnings-as-errors`(clean 뒤): 완료, 경고·오류 0줄.
- 돌연변이 검사(스크래치 사본, 규칙 하나씩 되돌림) 14개 모두 테스트 실패로 잡힘: 장치 무시, 왼쪽 버튼 조건, Two-Fix 실제 접촉 조건 네 곳, One-Fix 실제 떼기, 전환 탭 실제 착지·떼기 두 곳, `physicalTravel` 반전, `endGestures` 의 자동 스크롤 종료 누락, 클릭의 그리기 취소 누락, 프레임의 기한 정산 누락, `cancelWindowManipulation` 무시. 마지막 네 개는 기존 테스트와 무작위 불변식 테스트가 의미 있게 실패하는지 보려고 넣었다. 무작위 불변식 테스트는 앞의 두 개를 잡았고, 뒤의 두 개는 기존 계약 테스트가 잡았다.

### 12.1 성능 (`RecognizerPerformanceTests`)

입력: 손가락 5개가 모두 닿은 프레임 1만 개. 다섯 손가락이 0.1초마다 무작위 목표로 움직인다(고정 시드). 구성은 모든 제스처 바인딩과 문자 인식(두 방식) 켬. 측정은 `ContinuousClock`, 프레임마다 `process` 호출 시간.

| 빌드 | 1만 프레임 합계 | 프레임당 평균 | 가장 느린 프레임 | 125Hz 주기(8ms) 대비 평균 |
| --- | --- | --- | --- | --- |
| debug (`swift test`, 3회) | 54~58ms | 5.4~5.8µs | 25~76µs | 약 0.07% |
| release (`swift test -c release`, 스크래치 사본, 3회) | 5.0~5.2ms | 0.50~0.52µs | 14~17µs | 약 0.006% |

테스트는 debug 평균이 0.8ms(주기의 10%) 미만인지 확인한다. 측정한 기계는 이 개발 Mac 하나이고, 실제 앱의 잠금·채널 비용은 포함하지 않는다. 문자 판정이 도는 프레임(힌트, 그리기 종료)은 엔진 2 측정(313점 경로 debug 2.3ms, release 0.09ms)을 따른다.
