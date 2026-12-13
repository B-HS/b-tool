# 첫 실기 확인 순서

작성일 2026-12-12. 실제 트랙패드로 처음 확인하는 순서다. 위에서부터 차례로 한다. 앞 단계가 실패하면 뒤 단계는 의미가 없으므로 멈추고 "문제가 있을 때"를 본다. 지금까지 실제 터치 프레임은 한 번도 관찰하지 못했고, 좌표 방향·상태 번호·임계값은 모두 미검증이다. 각 항목의 상세 목록은 [system-manual-checks.md](system-manual-checks.md) 와 [ui-manual-checks.md](ui-manual-checks.md) 에 있다.

## 1. 확인할 빌드 열기

- [ ] 이미 떠 있는 FourGesture 가 있으면 메뉴 막대 아이콘 > FourGesture 종료로 끈다.
- [ ] 저장소 루트에서 `start.sh` 로 빌드해 연다. 실행 중인 사본은 스크립트가 끝내고 새 빌드를 연다. 키체인에 Developer ID Application 이나 Apple Development 인증서가 있으면 그것으로 서명하므로 다시 빌드해도 권한이 유지된다. 출력이 `서명: ad-hoc` 이면 빌드할 때마다 권한을 지웠다가 다시 줘야 한다.

```bash
./start.sh
```

- [ ] 실행 중인 것이 방금 만든 빌드인지 확인한다. 한 줄만 나오고 경로가 `build/Build/Products/Debug/FourGesture.app` 로 끝나야 한다. 두 줄이거나 다른 경로면 나머지를 종료하고 다시 연다.

```bash
ps -axo pid,lstart,command | grep '[F]ourGesture.app/Contents/MacOS'
```

## 2. 손쉬운 사용 권한

- [ ] 권한이 없으면 설정 창이 일반 탭으로 저절로 열린다. "허용 안 됨" 과 "권한 요청…" 이 보여야 한다.
- [ ] "권한 요청…" 또는 "시스템 설정 열기" 로 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용을 열고 FourGesture 를 켠다.
- [ ] 1초 안에 일반 탭이 "허용됨", "클릭·스크롤 처리: 켜짐" 으로 바뀐다.
- [ ] 1단계 조사에서 남았을 수 있는 "MTProbe" 항목이 같은 목록에 있으면 선택해 `−` 로 지운다. 터미널로 지우려면 `tccutil reset Accessibility com.bhs.fourgesture.mtprobe` 를 직접 실행한다.

## 3. 트랙패드 입력 (가장 중요)

- [ ] 일반 탭 "트랙패드" 에 기기가 보이고 상태가 "사용 가능" 이다.
- [ ] 트랙패드에 손가락 1개를 올리면 "터치 입력: 받음", "지금 닿은 손가락: 1". 2~5개로 늘리면 숫자가 따라가고, 모두 떼면 0 이 된다.
- [ ] 설정 창 위 터치(v0.1.0 충돌, `docs/bug/settings-window-crash-2026-12-13.md`): 손쉬운 사용이 "허용됨" 인 상태에서 커서를 설정 창 안에 둔 채 손가락을 대고 떼기를 열 번쯤 한다. 일반·제스처·문자·인식·정보 탭에서 각각 한다. 제스처 탭에서는 동작 선택 팝업 위, 일반 탭에서는 "로그인 시 열기" 스위치 위에서도 한다. 기대: 앱이 계속 떠 있다(메뉴 막대 아이콘 유지), `ls ~/Library/Logs/DiagnosticReports | grep -i FourGesture` 에 새 보고서가 없다.
- [ ] 실패하면(숫자가 안 바뀜) 이후 단계를 하지 않는다. "문제가 있을 때" 의 프로브부터 실행한다.

## 4. 바인딩 지정과 제스처 확인

새로 설치한 앱에는 바인딩이 없다(2026-12-13 사용자 결정). 먼저 아래 제스처에 동작을 지정한 뒤 확인한다. [system-manual-checks.md](system-manual-checks.md) 의 "키 합성과 앱별 예외", [ui-manual-checks.md](ui-manual-checks.md) 의 "제스처·문자 탭" 에 더 많은 항목이 있다. Safari 에 탭 두 개와, 닫아도 되는 탭 하나를 준비한다. 일반 탭의 "마지막으로 인식한 제스처" 가 인식 결과를 보여 준다.

- [ ] 설정 > 제스처 탭의 "모든 앱" 에 "아직 지정한 동작이 없습니다…" 안내가 보이고 모든 행이 "동작 안 함" 인지 본다. v0.1.0 에서 설정을 한 번이라도 바꿨다면 그때 저장된 바인딩(예전 기본 바인딩 포함)이 그대로 보인다. 처음부터 하려면 "모두 지우기…" 를 쓴다.
- [ ] "모든 앱" 에 다음을 지정한다: One-Fix Left-Tap 이전 탭, One-Fix Right-Tap 다음 탭, One-Fix One-Slide 창 이동 / 크기 조절, One-Fix Two-Slide-Down 닫기 / 탭 닫기, Three-Finger Tap 가운데 클릭, Pinky-To-Index 확대/축소, Index-To-Pinky 최소화. One-Fix-Press Two-Slide-Down 은 비워 둔다(Quit 같은 동작은 지금 확인하지 않는다).
- [ ] "프리셋 내보내기…" 로 지금 바인딩을 파일로 남겨 둔다. 이후 확인 중에 바인딩을 지워도 "프리셋 가져오기…" 로 되돌릴 수 있다.
- [ ] One-Fix Right-Tap(검지를 올려 둔 채 그 오른쪽을 중지로 탭): 다음 탭. 왼쪽을 탭하면 이전 탭.
- [ ] One-Fix One-Slide(검지를 올려 둔 채 중지를 아래로): 모드가 켜지고, 한 손가락으로 커서를 움직이면 커서 아래 창이 따라 움직인다(위로 밀어 시작하면 크기 조절). 트랙패드를 누르거나 한 손가락으로 제자리를 탭하면 끝난다.
- [ ] One-Fix Two-Slide-Down(검지를 올려 둔 채 중지와 약지를 함께 아래로): 커서 아래 창의 탭이 닫힌다. 닫아도 되는 탭에서만 한다. Press 변형(검지로 누른 채)은 지금 하지 않는다.
- [ ] Three-Finger Tap: 링크 위에서 가운데 클릭(새 탭으로 열림). 지정한 뒤에는 시스템의 "찾아보기 및 데이터 탐지기" 와 겹치므로 일반 탭 "시스템 제스처와 겹침" 에 보인다. 시스템 설정 > 트랙패드에서 끄면 사라진다.
- [ ] Pinky-To-Index(소지부터 검지까지 차례로 올린 뒤 한꺼번에 뗌): 커서 아래 창 줌. 반대 순서는 최소화.
- [ ] 기대와 다르면 어느 제스처가 어떻게 나왔는지(마지막으로 인식한 제스처 표시, 방향이 뒤집혔는지, 전혀 안 나오는지) 적어 둔다. 좌표 방향이나 임계값 문제일 수 있고, 인식 탭의 민감도·탭 시간으로 먼저 조정해 본다.

## 5. 실행 중 권한 끄기

- [ ] 마우스와 키보드가 모두 쓸 수 있는 상태에서, 시스템 설정 > 손쉬운 사용에서 FourGesture 를 끈다.
- [ ] 키보드와 마우스 입력이 멈추지 않고 1초 안에 메뉴 막대 아이콘이 "손쉬운 사용 권한 필요" 로 바뀐다. 멈추거나 끊기면 즉시 보고한다(플랫폼 노트 b3 의 위험). 앱이 이 위험을 앱 안에서 안내한다: 권한은 FourGesture 를 종료한 뒤에 끄는 것이 안전하다.
- [ ] 다시 켜면 1초 안에 "허용됨" 으로 돌아온다.

## 6. 로그인 시 열기

Debug 빌드 위치에서는 켤 수 없다. `/Applications` 에 둔 사본으로 확인한다.

- [ ] 현재 앱을 종료한 뒤 `ditto build/Build/Products/Debug/FourGesture.app /Applications/FourGesture.app` 로 복사하고 연다. 권한은 이 사본에 다시 준다.
- [ ] 일반 탭 "로그인 시 열기" 를 켠다. 승인 대기이면 시스템 설정의 로그인 항목에서 허용하고 "다시 확인" 을 누른다.
- [ ] 로그아웃 후 다시 로그인하면 앱이 떠 있고(메뉴 막대 아이콘), 권한이 있으면 설정 창은 열리지 않는다.
- [ ] 확인이 끝나면 필요 없는 사본을 지운다. 같은 번들이 두 개 있으면 나중 사본이 먼저 사본의 설정 창을 열고 종료한다.

## 7. 문제가 있을 때

- [ ] 터치 프레임 프로브(20초 동안 손가락 1~3개를 올리고 위·오른쪽으로 민다). 앱을 종료한 상태에서 실행한다. 기대: 프레임 수 > 0, x 오른쪽 증가, y 위쪽 증가, 상태 3→4→5, 마지막에 접촉 없는 프레임. 결과 파일을 보고에 첨부한다.

```bash
PROBE_DIR="$(mktemp -d)"
swiftc -swift-version 6 -O -o "$PROBE_DIR/probe-multitouch" docs/utils/probe-multitouch.swift
"$PROBE_DIR/probe-multitouch" 20 "$PROBE_DIR/probe-result.txt"
echo "$PROBE_DIR/probe-result.txt"
```

- [ ] 프레임 0개이면 시스템 설정 > 개인정보 보호 및 보안 > 입력 모니터링에 FourGesture 가 있는지 본다.
- [ ] 앱 로그. 일반 탭의 로그 수준을 "자세히" 나 "디버그" 로 바꾼 뒤 다른 터미널에서 본다.

```bash
log stream --predicate 'subsystem == "com.bhs.fourgesture"' --level debug
```

- [ ] 지난 로그 보기: `log show --last 10m --predicate 'subsystem == "com.bhs.fourgesture"' --level debug`
- [ ] 크래시 보고서: `ls ~/Library/Logs/DiagnosticReports | grep -i FourGesture`
- [ ] 설정이 꼬였을 때: 앱을 종료하고 `~/Library/Application Support/FourGesture/settings.json` 을 옮겨 두면 기본값(바인딩 없음)으로 시작한다. 바인딩만 다시 시작하려면 앱 안의 "모두 지우기…" 나 "프리셋 가져오기…" 를 쓴다.
- [ ] 나머지 실기 항목은 [system-manual-checks.md](system-manual-checks.md) 와 [ui-manual-checks.md](ui-manual-checks.md) 를 위에서부터 한다.
