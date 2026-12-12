# 엔진 검토에서 고친 결함 (2026-12-12)

자세한 대조와 근거는 `docs/memory/engine-review.md` 9절에 있다. 모두 실기가 아니라 합성 프레임(`TouchFrameScript`)으로 재현했다.

## 1. 두 번째 장치의 진행 중 터치를 넘겨받아 탭이 나옴

- 증상: 장치 A 를 쓰는 동안 장치 B 에 세 손가락을 올려 두었다가, A 를 뗀 뒤 B 의 손가락을 0.25초 안에 떼면 Three-Finger Tap 이 나왔다.
- 원인: A 의 빈 프레임으로 소유가 풀리면 B 의 손가락이 그 순간 착지한 것으로 추적되었다.
- 해결: 다른 장치 소유 중에 접촉을 보낸 장치는 자기 빈 프레임까지 무시한다(`TouchPreprocessor`).
- 회귀 테스트: `RealUseFalsePositiveTests.testFingersRestingOnSecondDeviceAreIgnoredAfterFirstDeviceReleases`

## 2. One-Fix 탭 대기 중 보조 클릭이 삼켜짐

- 증상: 검지를 올려 둔 채 중지를 대고 누른 보조 클릭(오른쪽 클릭)이 `.suppress` 되었다.
- 원인: 클릭 억제가 버튼 종류를 보지 않았다. 사양 4절은 왼쪽 마우스 다운만 삼킨다.
- 해결: 억제를 `MouseButton.left` 로 한정했다(`TrackpadGestureRecognizer.buttonDown`).
- 회귀 테스트: `OneFixGestureTests.testOnlyLeftButtonIsClaimedWhileTapIsPending`

## 3. 옆 엄지 필터 떨림을 탭으로 셈

- 증상: 두 손가락을 올리고 엄지가 x = 0.1 경계에 있으면 Two-Fix Index-Double-Tap(기본 Refresh)이 0.16초에 5번 나왔다. 같은 원인으로 One-Fix Tap 과 Move / Resize 전환도 나올 수 있었다.
- 원인: 옆 엄지 필터는 매 프레임 다시 판정하므로 필터 후 손가락 수가 프레임마다 바뀐다. 탭 판정은 손가락 수 변화를 착지·떼기로 보았다.
- 해결: One-Fix Tap 발동, Two-Fix Double-Tap 네 단계, 전환 탭의 시작과 끝은 실제 착지(`hasLandedFinger`)·떼기(`hasLiftedFinger`)일 때만 진행한다. 필터 규칙은 그대로다.
- 회귀 테스트: `RealUseFalsePositiveTests` 의 옆 엄지 떨림 테스트 5개
