# macOS 26·27 플랫폼 검증 노트

FourGesture 구현자가 근거로 삼는 플랫폼 사실이다. 항목마다 사실, 확인 방법, 실제 결과, 구현 권장안을 적고, 확인하지 못한 것은 마지막 "미검증 사항" 에 모은다.

- 검증일: 2026-12-12
- 검증 환경: macOS 27.2 (빌드 26B123), Xcode 27.2 (SDK `MacOSX27.2.sdk`, 26 전용 SDK 는 설치되어 있지 않음), Swift 6.4.2, Apple Silicon MacBook Pro, 내장 Force Touch 트랙패드 1개, 외부 USB 키보드·포인팅 장치 연결
- macOS 26 실기는 없다. 26 관련 결론은 `-target arm64-apple-macos26.0` 컴파일과 API 가용성 표기로만 확인했다.
- 프로브: `docs/utils/probe-multitouch.swift`, `docs/utils/probe-cursor-window.swift`(i절, 2026-12-13) (실행 방법은 맨 아래)

## 핵심 결론

1. `MultitouchSupport` 는 `dlopen` + `dlsym` 으로 쓴다. 필요한 심볼은 27.2 런타임에 모두 있고, ad-hoc 서명 + Hardened Runtime 앱에서도 로드·열거·콜백 등록·시작이 오류 없이 된다.
2. 터치 레코드는 96바이트, 프레임당 최대 32개, 콜백은 기기마다 MultitouchSupport 가 만든 전용 스레드에서 호출된다. 레이아웃은 MIT 공개 헤더 두 곳과 Apple 의 자체 접근자 함수 디스어셈블리가 일치한다.
3. 실제 터치 프레임은 관찰하지 못했다. 검증 시간 동안 사용자가 외부 포인팅 장치만 써서 트랙패드 입력이 없었다. 필드 값의 의미(좌표 범위, 상태 값 순서)는 런타임 미검증이다.
4. 권한은 손쉬운 사용(Accessibility) 하나로 모은다. 활성 이벤트 탭, 이벤트 post, AX 창 조작이 모두 여기에 걸린다. 원시 터치 수신 자체의 TCC 요구 여부는 프레임 미관찰로 결론을 내지 못했다(등록·시작 단계에서는 권한 없이 성공).
5. Mission Control·앱 Exposé·데스크탑 보기·Apps(구 Launchpad) 는 `CoreDockSendNotification` 한 함수로 실행된다. 시스템의 `Mission Control.app`, `Apps.app` 이 정확히 이 방식으로 구현되어 있다. 27.2 에는 `Launchpad.app` 이 없고 `Apps.app` 이 있다.
6. 시스템 제스처는 앱이 억제할 수 없다고 보고 설계한다. 사용자 설정을 읽어 충돌을 경고하는 쪽이 현실적이다. 설정은 `CFPreferences` 와 IORegistry 양쪽에서 권한 없이 읽힌다.
7. Private framework 로드, 이벤트 탭, AX 에 entitlement 는 필요 없다. App Sandbox 는 쓰지 않는다. 공증은 App Review 가 아니다.
8. 활성 이벤트 탭이 살아 있는 동안 손쉬운 사용 권한을 끄면 시스템 입력 전체가 멈춘다는 보고가 있다(Sequoia, Tahoe, 그리고 포럼에 "Golden Gate" 로 표기된 버전). 권한 상실을 감지하면 탭부터 끄는 처리가 필수다.
9. (2026-12-13 추가) 자기 프로세스로 가는 AX 요청은 호출 스레드에서 AppKit·SwiftUI 접근성 코드를 실행한다. 커서 아래 앱은 `NSWindow.windowNumber(at:)`(마우스를 통과시키는 창을 건너뜀)와 창 목록의 소유 pid 로 정하고, 다른 프로세스의 앱 요소에만 AX 를 묻는다(i절).

---

## a. MultitouchSupport.framework

### a1. 위치와 로드 방법

사실
- 런타임 경로는 `/System/Library/PrivateFrameworks/MultitouchSupport.framework/Versions/A/MultitouchSupport` 이고 바이너리는 dyld 공유 캐시 안에 있다(디스크에는 심볼릭 링크와 `Resources` 만 있다).
- Xcode 27.2 SDK 에 `MultitouchSupport.tbd` 가 있다(`current-version: 10410.4`, 대상 `arm64e-macos`, `x86_64-macos`). 공개 프레임워크 tbd 도 같은 대상 표기이고, arm64 앱이 이 tbd 로 링크된다.
- 직접 링크와 `dlopen` 둘 다 동작한다.

확인 방법
- `ls` 로 프레임워크 구조, SDK 의 tbd 내용 확인
- `dyld_info -exports`, `-linked_dylibs`, `-disassemble` 로 공유 캐시 안 바이너리 분석
- 직접 링크 시험: `@_silgen_name("MTDeviceCreateList")` 선언 + `swiftc -target arm64-apple-macos26.0 -F $SDK/System/Library/PrivateFrameworks -framework MultitouchSupport`
- 프로브의 `dlopen(..., RTLD_LAZY)`

실제 결과
- 직접 링크 빌드 성공, 실행 시 `linked deviceCount=1`. `otool -L` 에 `MultitouchSupport ... current version 10410.4.0` 이 기록된다.
- 링크 옵션 없이 같은 코드를 빌드하면 `Undefined symbols ... _MTDeviceCreateList` 로 실패한다(즉 공개 SDK 경로에는 없다).
- `dlopen` 성공(CLI, LaunchServices 로 띄운 Hardened Runtime 앱 둘 다).

구현 권장안
- `dlopen` + `dlsym` + `@convention(c)` 타입으로 `unsafeBitCast` 한다. 이유: 심볼이 빠진 OS 에서도 앱이 실행되어 "지원하지 않는 시스템" 을 안내할 수 있고, CI 러너 SDK 에 private tbd 가 있는지에 의존하지 않으며, `@_silgen_name` 같은 밑줄 속성을 쓰지 않는다.
- 시작 시 필수 심볼을 한 번에 검사하고 하나라도 없으면 제스처 엔진을 끄고 상태를 UI 에 보인다.

### a2. 심볼 존재 (27.2 런타임, dlsym)

필수로 쓸 심볼은 모두 존재한다.

| 심볼 | 결과 | 비고 |
| --- | --- | --- |
| `MTDeviceCreateList` | 있음 | `CFMutableArrayRef` (+1) 반환 |
| `MTRegisterContactFrameCallbackWithRefcon` | 있음 | 권장 등록 함수 |
| `MTRegisterContactFrameCallback` | 있음 | refcon 없는 구형 |
| `MTUnregisterContactFrameCallback` | 있음 | 해제는 이것 하나뿐 |
| `MTUnregisterContactFrameCallbackWithRefcon` | 없음 | 존재하지 않는 이름. 쓰지 말 것 |
| `MTDeviceStart`, `MTDeviceStop`, `MTDeviceIsRunning` | 있음 | |
| `MTDeviceIsBuiltIn`, `MTDeviceGetDeviceID` | 있음 | |
| `MTDeviceGetSensorSurfaceDimensions`, `MTDeviceGetSensorDimensions` | 있음 | |
| `MTDeviceGetFamilyID`, `MTDeviceGetDriverType`, `MTDeviceGetTransportMethod` | 있음 | |
| `MTDeviceIsOpaqueSurface`, `MTDeviceSupportsForce`, `MTDeviceSupportsActuation`, `MTDeviceIsMTHIDDevice` | 있음 | |
| `MTDeviceGetService`, `MTDeviceCreateFromDeviceID`, `MTDeviceGetGUID`, `MTDeviceIsAlive` | 있음 | |
| `MTDeviceCreateDefault`, `MTDeviceIsAvailable`, `MTDeviceRelease` | 있음 | |
| `MTDeviceScheduleOnRunLoop`, `MTDeviceCreateMultitouchDispatchSource` | 있음 | 시그니처 미확인, 쓰지 않는다 |
| `MTRegisterPathCallback`, `MTUnregisterPathCallback` | 있음 | |
| `MTActuatorCreateFromDeviceID`, `MTActuatorActuate` | 있음 | 햅틱. 시그니처 미확인 |

확인 방법: SDK tbd 심볼 목록(282개), `dyld_info -exports`(334줄), 프로브의 `dlsym`.

### a3. 함수 시그니처 (디스어셈블리로 확인)

공개 MIT 헤더([OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport), [M5MultitouchSupport](https://github.com/mhuusko5/M5MultitouchSupport))의 선언을 27.2 바이너리의 arm64e 코드와 대조했다. 아래는 레지스터 사용으로 확인한 결과다.

| 함수 | 확인된 시그니처 | 근거 |
| --- | --- | --- |
| `MTDeviceCreateList` | `() -> CFMutableArrayRef` | `CFArrayCreateMutable` 후 드라이버 타입 0,1,2,4,3… 별 목록을 덧붙여 반환 |
| `MTRegisterContactFrameCallbackWithRefcon` | `(MTDeviceRef, callback, void *refcon) -> bool` | 슬롯 4개(`device+0x190`)를 돌며 빈 칸에 저장, 꽉 차면 0 반환 |
| `MTRegisterContactFrameCallback` | `(MTDeviceRef, callback) -> bool` | 같은 슬롯, refcon 을 0 으로 저장 |
| `MTUnregisterContactFrameCallback` | `(MTDeviceRef, callback) -> bool` | 함수 포인터가 같은 첫 슬롯만 비운다. 잠금 없음 |
| `MTDeviceStart` | `(MTDeviceRef, int32 mode) -> OSStatus` | mode 0 이면 전용 pthread 생성 |
| `MTDeviceStop` | `(MTDeviceRef) -> OSStatus` | |
| `MTDeviceIsRunning` | `(MTDeviceRef) -> bool` | |
| `MTDeviceIsBuiltIn`, `MTDeviceSupportsForce`, `MTDeviceSupportsActuation`, `MTDeviceIsMTHIDDevice` | `(MTDeviceRef) -> bool` | |
| `MTDeviceGetDeviceID` | `(MTDeviceRef, uint64_t *) -> OSStatus` | NULL 인자면 `0xE00002C2` |
| `MTDeviceGetSensorSurfaceDimensions` | `(MTDeviceRef, int32 *width, int32 *height) -> OSStatus` | 단위 1/100 mm |
| `MTDeviceGetSensorDimensions` | `(MTDeviceRef, int32 *rows, int32 *cols) -> OSStatus` | |
| `MTDeviceGetFamilyID`, `MTDeviceGetDriverType`, `MTDeviceGetTransportMethod` | `(MTDeviceRef, int32 *) -> OSStatus` | |
| `MTDeviceGetService` | `(MTDeviceRef) -> io_service_t` | |
| `MTDeviceRelease` | `(MTDeviceRef) -> void` | 내부가 스텁 하나로 꼬리 호출뿐이다. 같은 스텁이 `MTDeviceIsAvailable` 에서 `MTDeviceCreateDefault` 결과를 해제하는 데 쓰여 `CFRelease` 로 판단 |

콜백 시그니처

```swift
typealias MTContactFrameCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32, UnsafeMutableRawPointer?) -> Void
```

인자 순서: device, 터치 레코드 시작 주소(96바이트 간격), 터치 개수, timestamp, frame 번호, refcon.

근거: `MTAlg_IssueContactFrameCallbacks` 가 `x0=device`, `x1=스택 버퍼`, `x2=개수`, `d0=timestamp`, `x3=frame`, `x4=refcon` 으로 `blraaz` 호출하고 반환값을 쓰지 않는다. 구형 헤더의 `int` 반환과 `void` 반환 모두 호출 규약상 문제없다.

### a4. 터치 레코드 레이아웃

크기 96바이트(0x60), 프레임당 최대 32개(버퍼 0xC00).

| 오프셋 | 타입 | 이름(공개 헤더 기준) | 근거 |
| --- | --- | --- | --- |
| 0 | Int32 | frame | 헤더 2곳 |
| 8 | Double | timestamp | 헤더 2곳 |
| 16 | Int32 | pathIndex (identifier) | 헤더 2곳. 손가락이 붙어 있는 동안 유지되는 경로 번호 |
| 20 | Int32 | state | `MTContact_isActive` 가 `+0x14` 를 상태로 읽음 |
| 24 | Int32 | fingerID | 헤더 2곳 |
| 28 | Int32 | handID | 헤더 2곳 |
| 32, 36 | Float ×2 | 정규화 위치 x, y | `MTContact_getCentroidPixel` 이 `+0x20` 을 좌표로 씀 |
| 40, 44 | Float ×2 | 정규화 속도 x, y | 헤더 2곳 |
| 48 | Float | zTotal (총 정전 용량, 크기) | `MTContact_isActive`, 프레임 포함 판정이 `+0x30 > 0` 을 씀 |
| 52 | Int32/Float | 미상 (`field9` 또는 `pressure`) | 헤더마다 이름이 다르다 |
| 56 | Float | angle (라디안) | `MTContact_getEllipseOrientationDegrees` 가 `+0x38` 을 각도로 변환 |
| 60 | Float | majorAxis | `MTContact_getEllipseMajorAxisRadius` = `+0x3c` |
| 64 | Float | minorAxis | `MTContact_getEllipseMinorAxisRadius` = `+0x40` |
| 68, 72 | Float ×2 | 절대 위치 (mm 로 알려짐) | 헤더 2곳 |
| 76, 80 | Float ×2 | 절대 속도 | 헤더 2곳 |
| 84, 88 | Int32 ×2 | 미상 | |
| 92 | Float | zDensity | 헤더 2곳 |

추가로 확인한 동작
- 프레임에 들어가는 접촉: `zTotal > 0` 이거나 `state` 가 1~7. `MTContact_isActive` 는 `zTotal > 0` 이거나 `state` 가 1~6.
- 콜백 호출 조건: 현재 접촉 수가 1 이상이거나 직전 프레임 접촉 수가 1 이상일 때. 즉 마지막 손가락이 떨어지면 접촉 0개 프레임이 정확히 한 번 온다(`device+0x778` 에 직전 개수 저장). 제스처 종료 판정에 이 빈 프레임을 쓴다.

구현 권장안
- Swift 구조체를 C 레이아웃으로 가정하지 말고 `UnsafeRawPointer.loadUnaligned(fromByteOffset:as:)` 와 오프셋 상수 한 곳(`TouchRecordOffset`)으로 읽는다. 프로브가 이 방식이다.
- 콜백 안에서 필요한 필드만 값 타입(`Sendable` struct)으로 복사하고 포인터는 콜백 밖으로 내보내지 않는다(버퍼는 프레임워크 스택이다).
- 손가락 식별은 `pathIndex` 를 쓴다.

### a5. 상태 값

공개 헤더 두 곳이 같은 이름을 쓴다. 런타임 관찰은 못 했다.

| 값 | 이름 | 권장 해석 |
| --- | --- | --- |
| 0 | NotTracking | 무시 |
| 1 | StartInRange | 근접(아직 접촉 아님) |
| 2 | HoverInRange | 근접 |
| 3 | MakeTouch | 접촉 시작 |
| 4 | Touching | 접촉 중 |
| 5 | BreakTouch | 떼는 중 |
| 6 | LingerInRange | 뗀 직후 근접 |
| 7 | OutOfRange | 범위 이탈 |

구현 권장안: "손가락 수" 는 상태 3·4·5(MakeTouch, Touching, BreakTouch)를 센다. 계약(`TouchPhase.isInContact`, `docs/memory/architecture.md` 2.1 절)이 엔진과 시스템에 같은 규칙을 정했고, 브리지는 상태 5 레코드도 `TouchFrame` 에 넣는다. 상태 번호와 이름의 대응은 실기 터치로 프로브를 돌려 확정해야 한다(미검증 사항 참고).

### a6. 이 Mac 의 기기 정보 (프로브 결과)

```text
deviceCount=1
[0] deviceID=<18자리 값, 기록 생략> builtIn=true running=false
[0] surface(1/100mm)=15600x9600 sensor(rows x cols)=22x30
[0] familyID=111 driverType=4 transport=255
[0] opaque=false force=true actuation=true mthid=true
[0] service class=AppleMultitouchDevice
[0] ioreg Product=Apple Internal Keyboard / Trackpad, Transport=FIFO, MT Built-In=1, MTHIDDevice=1,
          Family ID=111, Multitouch ID=<deviceID 와 같은 값>, ReportInterval=8000
[0] ioreg MultitouchPreferences present=true
```

- `MTDeviceGetDeviceID` 값과 IORegistry `Multitouch ID` 가 같다.
- `ReportInterval=8000`(µs) 이므로 기대 프레임 속도는 약 125 Hz 다(런타임 미측정).
- `MTDeviceIsOpaqueSurface` 가 내장 트랙패드에서 `false` 다. 트랙패드 판별에 쓰지 않는다.
- `MTDeviceIsMTHIDDevice` 가 `true` 다. 프레임워크 안에서 이 플래그는 캐시·조회에만 쓰이고 콜백 경로를 바꾸지 않는다(`+0x868` 참조가 두 곳뿐).
- `MTDeviceStart` 시 프레임워크가 표준 출력에 `*** Recognized (0x6f) family*** (30 cols X 22 rows)` 를 찍는다. 앱 로그에 섞여도 무해하다.

### a7. 스레드와 수명

사실(디스어셈블리)
- `MTDeviceStart(device, 0)` 는 `MTDeviceCreateMultitouchRunLoopSource` 로 소스를 만들고 `pthread_create` 로 `mt_ThreadedMTEntry` 스레드를 띄운다. 이 스레드가 자기 `CFRunLoop` 에 소스를 붙이고 `CFRunLoopRun` 한다. 따라서 콜백은 메인 스레드가 아니라 기기별 전용 스레드에서 온다. 함수 이름 `mt_ThreadedMTEntry` 와 `MTDeviceCreateMultitouchRunLoopSource` 는 심볼로 확인했고, 외부 호출(`pthread_create`, `CFRunLoop*`)은 공유 캐시 스텁 이름이 해석되지 않아 인자 모양(`&thread, NULL, 시작 함수, 컨텍스트`)으로 추정했다. 런타임 스레드 확인은 미검증 사항 1번이다.
- mode 의 bit 0 이 켜져 있으면 스레드를 만들지 않는다. 이 경로는 쓰지 않는다.
- `MTUnregisterContactFrameCallback` 은 잠금 없이 슬롯만 비운다. 해제 직후에도 진행 중인 콜백이 refcon 을 쓸 수 있다.
- `MTDeviceRelease` 는 `CFRelease` 다(a3 표). `MTDeviceCreateList` 배열이 원소를 소유하므로, 따로 retain 하지 않은 원소에 이것을 부르면 과해제가 된다. 공개 예제 일부가 목록 원소에 `MTDeviceRelease` 를 부르니 그대로 따라 하지 않는다.

구현 권장안
- 시작: 목록 생성 → 기기마다 `MTRegisterContactFrameCallbackWithRefcon` → `MTDeviceStart(device, 0)`. 등록 반환값 `false`(슬롯 4개 소진)를 오류로 처리한다.
- 중지: `MTUnregisterContactFrameCallback` → `MTDeviceStop`. 기기 해제는 목록 배열을 놓는 것으로 끝낸다. 원소에 `MTDeviceRelease` 를 부르지 않는다.
- refcon 이 가리키는 객체는 앱 수명 동안 살아 있는 파이프라인 하나로 둔다. 기기 구분은 콜백 첫 인자(device 포인터)와 `MTDeviceGetDeviceID` 로 만든 표로 한다. 이렇게 하면 해제 경합으로 인한 use-after-free 가 생기지 않는다.

---

## b. 권한

### b1. 권한별 정리

| 기능 | TCC 서비스 (설정 화면) | 상태 조회 | 요청 |
| --- | --- | --- | --- |
| 활성 이벤트 탭 (`.defaultTap`) | Accessibility | `AXIsProcessTrusted()`, `CGPreflightPostEventAccess()` | `AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt: true])` 또는 `CGRequestPostEventAccess()` |
| 수동 이벤트 탭 (`.listenOnly`) | Input Monitoring (`ListenEvent`) | `CGPreflightListenEventAccess()`, `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` | `CGRequestListenEventAccess()` |
| `CGEvent.post` | Accessibility (`PostEvent`) | `CGPreflightPostEventAccess()` | `CGRequestPostEventAccess()` |
| AXUIElement 로 다른 앱 창 조작 | Accessibility | `AXIsProcessTrusted()` | `AXIsProcessTrustedWithOptions` |
| MultitouchSupport 콜백 | 결론 없음 (아래 b2) | | |

확인 방법
- SDK 헤더 `CGEvent.h`(10.15 의 Preflight/Request 네 함수), `AXUIElement.h`, `IOHIDLib.h`
- Apple 개발자 포럼: 수동 탭은 Input Monitoring(`ListenEvent`), 손쉬운 사용은 post 와 listen 을 모두 포함한다는 답변. 포럼 본문은 요청 제한으로 열지 못했고 웹 검색 요약으로만 확인했다(출처 목록).
- 프로브를 터미널(iTerm2, 이미 권한 있음)과 LaunchServices 로 띄운 독립 앱(권한 없음) 두 맥락에서 실행하고 `tccd` 로그 확인
- `CGEvent.h` 의 이벤트 탭 설명은 오래된 내용(`kCGHIDEventTap` 은 root 전용 등)이라 근거로 쓰지 않았다.

실제 결과
- 터미널 실행: `AXIsProcessTrusted=true`, Listen/Post 모두 granted (책임 프로세스 iTerm2 의 권한).
- 독립 앱 실행: 모두 false/unknown. `tccd` 로그상 네 조회가 전부 `preflight=yes` 였고 "does not allow prompting; returning Unknown" 으로 응답했다.
- 부작용 발견: 권한 없는 새 앱이 `AXIsProcessTrusted()`·`CGPreflightPostEventAccess()` 를 부르자 `universalAccessAuthWarn` 이 실행되고 `tccd` 가 `kTCCServiceAccessibility` 에 대해 `Modify` 이벤트를 발행했다. 대화상자 창이 열린 로그는 없었다. 이후 같은 앱의 `IOHIDCheckAccess` 는 `unknown` 에서 `denied` 로 바뀌었다. 즉 조회만 해도 손쉬운 사용 목록에 꺼진 항목이 생기는 것으로 보인다.

구현 권장안
- 요청하는 권한은 손쉬운 사용 하나다. 활성 탭·post·AX 를 모두 덮는다. 수동 탭(Input Monitoring)은 쓰지 않는다.
- 첫 실행 온보딩에서 사용자가 버튼을 누를 때만 `AXIsProcessTrustedWithOptions(prompt: true)` 를 부른다. 함께 설정 화면을 연다: `x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility` (앵커 `Privacy_Accessibility` 는 27.2 의 `SecurityPrivacyExtension.appex` 검색어 목록에 존재. URL 실제 동작은 미검증).
- 권한 변경 알림 API 는 공개되어 있지 않다. 앱 활성화(`NSApplication.didBecomeActiveNotification`) 때와, 권한이 없을 때 1~2초 간격 타이머로 `AXIsProcessTrusted()` 를 다시 읽는다.
- 권한을 얻은 뒤 이벤트 탭을 만든다. 권한이 없을 때 `CGEvent.tapCreate` 는 `nil` 을 돌려준다(포럼 보고, 이 Mac 에서는 실행하지 않음).
- TCC 는 코드 서명 신원에 묶인다. ad-hoc 서명 개발 빌드는 빌드마다 신원이 바뀌어 재허용이 필요할 수 있다. 개발 중에는 고정된 Apple Development 서명을 쓰는 편이 낫다(일반 지식, 이 Mac 에서 미검증).

### b2. MultitouchSupport 콜백의 권한

- 권한이 전혀 없는 독립 앱(ad-hoc + Hardened Runtime, LaunchServices 실행, 모든 preflight false/unknown)에서도 `dlopen`, `MTDeviceCreateList`(1개), 콜백 등록(`true`), `MTDeviceStart`(0), `MTDeviceIsRunning`(true), 해제·중지까지 오류 없이 끝났다.
- 기기의 `DeviceUsagePairs` 는 `(1,2)` 마우스, `(1,1)` 포인터, `(13,5)` 터치패드, `(0xFF00,12)` 벤더다. 키보드 usage `(1,6)` 가 없어 Input Monitoring 대상이 아닐 가능성이 높다.
- 그러나 같은 시간에 권한 있는 프로세스에서도 프레임이 0개였으므로(트랙패드 미사용) "권한 없이 프레임이 온다" 는 확인하지 못했다. 미검증 사항 1번이다.
- 계약은 이 경우를 위해 중립 상태 `MultitouchAvailability.framesNotReceived` 를 두었다. 시스템 트랙이 초반에 실기 프로브로 입력 모니터링 필요 여부를 확인하고, 필요하면 3단계에서 설정 화면 열기 같은 동작을 계약에 추가한다.

### b3. 활성 탭과 권한 철회 위험

- Apple 개발자 포럼 스레드 844416: 활성 `.defaultTap` 이 있는 상태에서 손쉬운 사용 권한을 끄거나 지우면 키보드·마우스 입력 전체가 멈춘다. 보고된 버전은 Sequoia, Tahoe, "Golden Gate"(작성자 표기, 어느 버전인지는 확인하지 않음). 탭 콜백이 이벤트를 그대로 돌려줘도 발생하고, `tapDisabledByTimeout`/`tapDisabledByUserInput` 이 오지 않는다. Apple DTS 는 버그 리포트로 처리하라고만 답했고 우회책은 없다.
- 구현 권장안: 탭이 켜진 동안 1초 간격으로 `AXIsProcessTrusted()` 를 확인하고 `false` 가 되는 즉시 `CGEvent.tapEnable(tap:enable: false)` 와 `CFMachPortInvalidate` 로 탭을 없앤다. 이 완화책의 효과는 미검증이다. 설정 UI 에 "권한을 끄기 전에 FourGesture 를 먼저 종료" 안내를 둔다.

---

## c. 디바이스 생명주기

### c1. 내장과 외장 구분

사실
- `MTDeviceIsBuiltIn` 이 내장 트랙패드에서 `true`. IORegistry `MT Built-In = Yes` 와 일치.
- 제품명 `Apple Internal Keyboard / Trackpad` 는 내장 키보드와 공유되므로 판별에 쓰지 않는다.
- 트랙패드 판별 후보: IORegistry `DeviceUsagePairs` 에 `(DeviceUsagePage=13, DeviceUsage=5)`(Digitizer/Touch Pad) 가 있다. Magic Mouse 도 MT 기기이므로 범위 밖 기기를 거를 기준이 필요하다.

구현 권장안
- 기기 분류: `MTDeviceIsBuiltIn` 으로 내장 여부, `MTDeviceGetService` 로 얻은 서비스의 `DeviceUsagePairs` 에 `(13,5)` 가 있으면 트랙패드로 본다. Family ID 하드코딩은 하지 않는다.
- Magic Trackpad·Magic Mouse 에서의 값은 미검증이다.

### c2. 연결·해제 감지

사실
- `IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching("AppleMultitouchDevice"), ...)` 이 상태 0 으로 등록되고 첫 반복자에서 내장 기기 1개(`MT Built-In=1`)를 돌려줬다. 이 서비스의 레지스트리 엔트리 ID 는 `MTDeviceGetService` 로 얻은 서비스의 ID 와 같았다.
- `kIOTerminatedNotification` 등록도 상태 0.
- 프레임워크 문자열에 `AppleMultitouchDevice`, `AppleMultitouchSPI`, `IOHIDEventService` 가 있다.

구현 권장안
- `IONotificationPortSetDispatchQueue` 로 전용 직렬 큐에 붙이고, 추가·제거 알림이 오면 디바운스(약 0.5초) 후 기기 목록 전체를 다시 만든다(모두 해제·중지 → 새 목록 → 등록·시작).
- 실제 Magic Trackpad 연결·해제 이벤트는 기기가 없어 미검증이다.

### c3. 잠자기·깨우기

사실
- 이 Mac 에서 잠자기를 실행하지 않았다(사용 중인 Mac). 직접 증거 없음.
- 공개 MIT 구현 두 곳이 모두 깨어날 때 기기를 다시 만든다: OpenMultitouchSupport 는 `NSWorkspaceWillSleepNotification` 에서 중지, `NSWorkspaceDidWakeNotification` 에서 재시작. M5MultitouchSupport 는 `DidWake` 에서 재시작.
- vslight 는 `didWake`, `screensDidWake`, `sessionDidBecomeActive`, `didBecomeActive` 를 듣고 깨어난 뒤 1초 지연 재확인을 한다(`Sources/Tools/Gestures/Core/System/SystemLifecycle.swift`, `AppModel.handleWake`).

구현 권장안
- `willSleep` 에서 중지, `didWake`·`screensDidWake`·`sessionDidBecomeActive` 에서 1초 뒤 목록 재생성. IOKit 알림과 같은 재생성 함수로 모은다.
- 세션 비활성(`sessionDidResignActive`, 빠른 사용자 전환) 동안은 액션 실행을 멈춘다.

---

## d. 시스템 기능 실행 방법

### d1. Dock 계열: `CoreDockSendNotification`

사실
- `/System/Applications/Mission Control.app`(`com.apple.exposelauncher`)의 실행 파일 전체가 `CoreDockSendNotification(name, 0)` 한 번 호출이다. 첫 인자를 `atoi` 해 0~2 이면 표에서 고르고 아니면 `com.apple.expose.awake` 를 쓴다.
  - 인자 없음 또는 `0`: `com.apple.expose.awake` (Mission Control)
  - `1`: `com.apple.showdesktop.awake` (데스크탑 보기)
  - `2`: `com.apple.expose.front.awake` (앱 Exposé)
- `/System/Applications/Apps.app`(`com.apple.apps.launcher`, LSUIElement)은 `CoreDockSendNotification("com.apple.launchpad.toggle", 0)` 한 번 호출이다.
- 27.2 의 `/System/Applications` 에 `Launchpad.app` 은 없다.
- 두 앱 모두 entitlement 가 없다(`codesign -d --entitlements -` 결과 비어 있음). 일반 앱도 같은 호출을 할 수 있다는 정황이다.
- `CoreDockSendNotification` 은 `ApplicationServices` 에서 `dlsym` 으로 찾힌다.

확인 방법: `dyld_info -imports`, `-section __TEXT __cstring`, `-disassemble`, `-fixups` 로 두 실행 파일 분석. 실제로 호출하지는 않았다(사용자 화면을 바꾸므로).

구현 권장안
- 기본: `dlsym(dlopen(ApplicationServices), "CoreDockSendNotification")` 을 `@convention(c) (CFString, Int32) -> Void` 로 호출. 권한 불필요로 보인다.
- 대체: 심볼이 없으면 `NSWorkspace.openApplication(at:configuration:)` 으로 `Mission Control.app` 을 인자 `0/1/2` 와 함께, 또는 `Apps.app` 을 실행한다. 공개 API 만 쓰지만 호출마다 프로세스가 하나 뜬다.
- 키 이벤트(Ctrl+Up 등)는 사용자 단축키 설정에 의존하고(기본값은 `com.apple.symbolichotkeys` 에 기록되지 않는다), post 권한이 필요하므로 쓰지 않는다.
- UI 이름은 "Launchpad" 대신 "앱(Apps)" 으로 한다. macOS 26 에 `Apps.app` 이 있는지는 26 실기에서 확인해야 한다.

### d2. 전체 화면, 최대화, 좌우 반 배치

사실 (iTerm2 권한으로 전면 앱 Chrome 의 포커스 창 속성을 읽기만 함)

```text
AXFullScreen listed=true settable=true
AXPosition listed=true settable=false
AXSize listed=true settable=true
AXMinimized listed=true settable=true
AXZoomButton listed=true settable=false
AXFullScreenButton listed=true settable=false
windowActions=["AXRaise"]
_AXUIElementGetWindow present=true
```

- `AXFullScreen` 은 공개 헤더에 상수가 없지만(헤더에는 `kAXFullScreenButtonAttribute` 만 있다) 27.2 에서 창 속성으로 나열되고 쓰기 가능하다.
- 그 순간 Chrome 창의 `AXPosition` 은 쓰기 불가였다. 창 상태(전체 화면 여부 등)는 확인하지 않았다. 위치 설정이 항상 가능한 것은 아니다.

구현 권장안
- 전체 화면: 포커스 창에 `AXFullScreen` 을 현재 값의 반대로 설정. 쓰기 불가면 `AXFullScreenButton` 요소에 `kAXPressAction`. 둘 다 안 되면 Ctrl+Cmd+F 키 post.
- 최대화·좌우 반: `AXUIElementIsAttributeSettable` 로 확인 후 `AXSize` → `AXPosition` → `AXSize` 순서로 설정한다(다른 화면으로 옮길 때 크기 제한에 걸리지 않게). 목표 영역은 창이 있는 화면의 `NSScreen.visibleFrame` 이고, AX 좌표는 주 화면 왼쪽 위 원점이므로 `y = 주화면높이 - (frame.maxY)` 로 변환한다(변환식은 구현 시 실기 확인).
- macOS 15 이후의 시스템 타일링 메뉴(Window > Move & Resize)나 Globe+Ctrl+화살표 키 post 는 현지화·플래그 동작이 미검증이라 기본 경로로 쓰지 않는다.

### d3. 가운데 클릭

- 새 이벤트 post: `CGEvent(mouseEventSource:mouseType: .otherMouseDown/.otherMouseUp, mouseCursorPosition: 현재 위치, mouseButton: .center)` 를 `.cghidEventTap` 에 post. PostEvent 권한 필요.
- N 손가락 클릭을 가운데 클릭으로 바꾸는 경우는 post 대신 활성 탭에서 들어온 `leftMouseDown/Up` 의 타입을 `otherMouseDown/Up` 으로, `.mouseEventButtonNumber` 를 2 로 바꿔 돌려준다. 새 이벤트가 생기지 않아 중복·순서 문제가 없다.
- 둘 다 실행하지 않았다(post 금지).

### d4. 미디어 키

사실 (SDK 헤더)
- `ev_keymap.h`: `NX_KEYTYPE_SOUND_UP=0`, `SOUND_DOWN=1`, `BRIGHTNESS_UP=2`, `BRIGHTNESS_DOWN=3`, `MUTE=7`, `PLAY=16`, `NEXT=17`, `PREVIOUS=18`, `FAST=19`, `REWIND=20`.
- `IOLLEvent.h`: `NX_SUBTYPE_AUX_CONTROL_BUTTONS=8`.
- `MRMediaRemoteSendCommand` 은 `MediaRemote.framework` 에 존재한다(호출하지 않음).

구현 권장안
- `NSEvent.otherEvent(with: .systemDefined, ..., subtype: 8, data1: (keyType << 16) | (down ? 0xA00 : 0xB00), data2: -1)` 로 down·up 두 이벤트를 만들어 `cgEvent?.post(tap: .cghidEventTap)`. PostEvent 권한 필요. 실행하지 않았으므로 동작은 미검증.
- MediaRemote 는 private 이고 최근 macOS 에서 접근 제한 보고가 있어 쓰지 않는다(제한 여부 자체는 미검증).

### d5. 스크롤 맨 위·아래

| 방법 | 장점 | 단점 |
| --- | --- | --- |
| Home/End 키 post (`kVK_Home=0x73`, `kVK_End=0x77`) | 브라우저·대부분의 `NSScrollView` 에서 동작, 부작용 적음 | 텍스트 편집기에서는 커서 대신 화면만 이동하거나 앱마다 다름 |
| Cmd+Up/Down | 브라우저·텍스트에서 동작 | Finder 에서 Cmd+Up 은 상위 폴더 이동 등 부작용 |
| 큰 스크롤 이벤트 post | 앱 공통 | 관성·애니메이션이 섞여 끝까지 가지 않을 수 있음 |
| AX 스크롤바 `AXValue` 0/1 설정 | 키 매핑 무관 | 웹 콘텐츠 등 AX 스크롤 영역이 없는 곳이 있음 |

구현 권장안: 기본은 Home/End 키, 설정에서 Cmd+Up/Down 으로 바꿀 수 있게 한다. 앱별 동작은 미검증이다.

### d6. 공통

- 키 이벤트 post 는 `CGEvent(keyboardEventSource:virtualKey:keyDown:)` + `flags` 로 만들고 down·up 을 짝으로 보낸다. PostEvent 권한 필요.
- 키 코드는 `HIToolbox/Events.h` 의 `kVK_*` 를 상수로 옮겨 쓴다.

---

## e. N 손가락 클릭과 시스템 제스처 충돌

### e1. 클릭 감지와 억제

사실
- 원시 터치 레코드에는 클릭(버튼) 정보가 없다(a4 필드 목록). 물리·Force Touch 클릭은 `leftMouseDown/Up` CGEvent 로 온다.
- 수동 탭 관찰(iTerm2 권한, 120초): 포인터 이동 25443회, 비연속 스크롤 25회, 연속 스크롤 0회, 왼쪽 클릭 1회, `NSEventTypeGesture(29)` 0회. 트랙패드 스크롤은 연속(`scrollWheelEventIsContinuous != 0`)이므로 이 시간의 입력은 외부 장치였다.

구현 권장안 (계약 개정 1 반영: 클릭 판정은 `Atomic` 접촉 수가 아니라 파이프라인 `Mutex` 안의 `buttonDown` 결과로 한다. `docs/memory/architecture.md` 2.4 절)
1. 손가락 수는 a5 의 규칙(상태 3·4·5)으로 센다. `Atomic<Int>` 접촉 수는 상태 표시용으로만 둔다.
2. 활성 탭(세션 위치, head insert)에서 `leftMouseDown`, `leftMouseDragged`, `leftMouseUp` 과 2손가락 클릭을 위해 `rightMouseDown/Up` 을 받는다.
3. `leftMouseDown` 에서 `buttonDown` 이 억제하거나 N 손가락 클릭으로 판정하면 `nil` 을 반환해 기본 클릭을 없애고, 억제 표시를 켠 뒤 액션을 순서 채널로 보낸다. 억제 표시가 켜진 동안의 `Dragged`·`Up` 도 `nil` 로 버리고 `Up` 에서 표시를 끈다. 클릭 시각은 CGEvent timestamp 가 아니라 콜백 진입 시각의 `systemUptime` 이다.
4. 가운데 클릭 매핑은 d3 의 제자리 변환을 쓴다.
5. 탭 콜백은 잠금 대기나 MainActor 호출 없이 바로 끝낸다. 지연되면 시스템이 `tapDisabledByTimeout` 으로 탭을 끈다(정확한 한도는 미확인). 이 이벤트나 `tapDisabledByUserInput` 이 오면 `CGEvent.tapEnable(tap:enable: true)` 로 다시 켠다.

MT 프레임과 클릭 이벤트의 도착 순서와 간격은 미검증이다. 클릭 순간 기준 최근 프레임(예: 50ms 이내)의 접촉 수를 쓰도록 구현하고 실기에서 조정한다.

### e2. 시스템 기본 제스처와의 충돌

이 Mac 의 현재 값(읽기 전용, `defaults read` 와 프로브의 `CFPreferencesCopyAppValue` 가 같은 값)

| 키 (`com.apple.AppleMultitouchTrackpad`) | 값 | 의미 | 겹치는 Jitouch 계열 제스처 |
| --- | --- | --- | --- |
| `Clicking` | 1 | 탭하여 클릭 | 1손가락 탭 |
| `TrackpadRightClick` | 1 | 2손가락 보조 클릭 | 2손가락 탭·클릭 |
| `TrackpadThreeFingerTapGesture` | 2 | 3손가락 탭으로 찾아보기 | 3손가락 탭 |
| `TrackpadThreeFingerDrag` | 0 | 3손가락 드래그 꺼짐 | 3손가락 이동·스와이프 |
| `TrackpadThreeFingerHorizSwipeGesture` | 2 | 3손가락 좌우: 전체 화면 앱 전환 | 3손가락 좌우 스와이프 |
| `TrackpadThreeFingerVertSwipeGesture` | 2 | 3손가락 상하: Mission Control/앱 Exposé | 3손가락 상하 스와이프 |
| `TrackpadFourFingerHorizSwipeGesture` | 2 | 4손가락 좌우 | 4손가락 좌우 스와이프 |
| `TrackpadFourFingerVertSwipeGesture` | 2 | 4손가락 상하 | 4손가락 상하 스와이프 |
| `TrackpadFourFingerPinchGesture` | 2 | 4손가락 핀치: Apps | 4손가락 핀치 |
| `TrackpadFiveFingerPinchGesture` | 2 | 5손가락 벌리기: 데스크탑 보기 | |
| `TrackpadTwoFingerFromRightEdgeSwipeGesture` | 3 | 오른쪽 가장자리에서 2손가락: 알림 센터 | 가장자리 스와이프 |
| `TrackpadTwoFingerDoubleTapGesture` | 1 | 스마트 확대 | 2손가락 더블 탭 |
| 전역 `com.apple.trackpad.forceClick` | 0 | 강한 클릭 찾아보기 꺼짐 | |

- 같은 키가 `com.apple.driver.AppleBluetoothMultitouch.trackpad`(외장 Magic Trackpad 용)에도 있고 이 Mac 에서는 값이 같다.
- IORegistry `AppleMultitouchDevice` 의 `MultitouchPreferences` 딕셔너리에도 같은 값이 있다(`version=12`).
- 값 0 은 꺼짐이다. 0 이 아닌 값의 세부 의미(예: 3·4손가락 좌우가 동시에 2 인 이유)는 시스템 설정 UI 와 대조하지 않았다. 충돌 판정은 "0 이 아니면 시스템이 그 제스처를 쓴다" 로 보수적으로 한다.

억제 가능성
- MT 클라이언트는 관찰만 하며 프레임을 소비하지 못한다. 시스템 스와이프(Spaces 전환, Mission Control)는 WindowServer·Dock 이 같은 HID 흐름에서 처리하므로 공개 API 로 막을 방법이 없다고 보고 설계한다.
- 탭하여 클릭, 2손가락 보조 클릭처럼 마우스 이벤트로 나오는 것은 활성 탭에서 버릴 수 있다. 찾아보기(3손가락 탭), 스마트 확대 등 제스처 이벤트를 탭에서 버릴 수 있는지는 미검증이다(`NSEventType.gesture=29`, `smartMagnify=32`, `quickLook=33`, `pressure=34` 는 SDK 확인).

구현 권장안
- 설정 화면에서 사용자가 켠 제스처와 위 키를 대조해 충돌을 경고하고 트랙패드 설정을 연다: `x-apple.systempreferences:com.apple.Trackpad-Settings.extension` (확장 번들 ID 는 27.2 에서 확인, URL 동작은 미검증). 3손가락 드래그는 손쉬운 사용 > 포인터 제어 쪽 설정이다.
- 기본 제스처 세트는 시스템 기본값과 겹치지 않는 것(예: 클릭 기반, 탭-홀드 계열)으로 고른다.
- 설정 읽기는 `CFPreferencesCopyAppValue(key, domain)` 로 한다. 샌드박스 없는 앱에서 동작함을 독립 앱 실행으로 확인했다. 값 변경 감지는 앱 활성화 때 다시 읽는 것으로 충분하다.

---

## f. Swift 6 strict concurrency 구조

사실
- 콜백은 MultitouchSupport 의 기기별 전용 스레드에서 온다(a7). 이벤트 탭 콜백은 탭 소스를 붙인 런루프 스레드에서 온다(`CGEvent.h`).
- 이벤트 탭 콜백은 이벤트를 버릴지 그 자리에서 정해야 하므로 `await` 가 필요한 actor 로는 접촉 수를 읽을 수 없다.
- 아래 구조가 `swiftc -swift-version 6 -strict-concurrency=complete -target arm64-apple-macos26.0` 에서 경고 없이 컴파일됨을 확인했다(실행은 하지 않음). 프로브도 같은 옵션으로 경고 없이 컴파일된다.

권장 구조

| 실행 위치 | 하는 일 |
| --- | --- |
| MT 전용 스레드(기기별), `@convention(c)` 콜백 | refcon 으로 `TouchPipeline`(Sendable, 앱 수명)을 얻는다. 레코드를 `[TouchPoint]`(Sendable 값)로 복사한다. `activeFingerCount: Atomic<Int>` 에 접촉 수를 저장한다. `Mutex<GestureEngine>.withLock` 안에서 프레임을 처리한다. 인식 결과가 있을 때만 MainActor 로 넘긴다. |
| 이벤트 탭 전용 스레드, `CGEventTapCallBack` | refcon 으로 같은 `TouchPipeline` 을 얻고 `activeFingerCount.load()` 로 이벤트를 통과시킬지 버릴지 정한다. |
| MainActor | `Task { @MainActor in actionRunner.perform(gesture) }` 로 받은 인식 결과를 액션으로 실행하고 UI 상태를 갱신한다. |

- `GestureEngine` 은 순수 값 타입 상태 기계(`mutating func process(frame:) -> [RecognizedGesture]`)로 두고 단위 테스트한다. 시스템 의존이 없어야 테스트가 쉽다.
- `TouchPipeline` 은 `final class ...: Sendable` 이고 저장 속성은 `let` + `Mutex`/`Atomic`(`Synchronization`, macOS 15+) 만 둔다. `@unchecked Sendable` 은 쓰지 않는다.
- C 콜백은 캡처 없는 클로저 리터럴을 `@convention(c)` 상수에 담는다. 컨텍스트는 `Unmanaged.passUnretained(pipeline).toOpaque()` 를 refcon 으로 넘긴다. 파이프라인은 앱 수명 객체이므로 retain 균형 문제가 없다.
- MainActor 로는 비동기로만 넘긴다. 콜백 스레드에서 `DispatchQueue.main.sync`, `MainActor.assumeIsolated` 를 쓰지 않는다. 경로(MT, 탭, 타이머)마다 `Task { @MainActor in }` 를 따로 만들면 처리 순서가 뒤바뀔 수 있으므로, 계약은 잠금 안에서 `AsyncStream` continuation 하나에 yield 하고 MainActor 의 소비 루프 하나가 처리하도록 정했다(`docs/memory/architecture.md` 3절).
- 이벤트 탭은 전용 `Thread` 에서 `CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)` 후 `CFRunLoopRun()`. 정지는 저장해 둔 `CFRunLoop` 에 `CFRunLoopStop`. `Thread` 클로저 안에서 `Mutex` 속성을 직접 캡처하면 "borrowed and cannot be consumed" 오류가 나므로 `[self]` 를 캡처한다. `UnsafeMutableRawPointer` 를 `@Sendable` 클로저에 캡처하면 경고가 나므로 refcon 은 클로저 안에서 만든다.
- 탭 스레드 QoS 는 `.userInteractive`.
- 프레임당 `Task` 생성은 하지 않는다(약 125 Hz). 인식 결과가 나올 때만 MainActor 로 넘긴다.
- 길게 누르기처럼 프레임이 없을 때도 시간이 흘러야 하는 인식은 빈 프레임(a4)과 직렬 큐의 `DispatchSourceTimer` 로 처리한다.

---

## g. Hardened Runtime, Developer ID, 공증

사실
- `codesign --force --sign - --options runtime` 으로 서명한 `.app`(flags `adhoc,runtime`)을 `open -n -W` 로 실행했을 때 `dlopen` 과 기기 시작이 성공했다. Library validation 이 켜진 상태에서도 시스템 private framework 로드는 허용된다.
- Apple 문서(`com.apple.security.cs.disable-library-validation`): Hardened Runtime 의 library validation 은 "Apple 이 서명했거나 같은 Team ID 로 서명된" 라이브러리만 로드를 허용한다. 시스템 프레임워크는 Apple 서명이므로 예외 entitlement 가 필요 없다.
- Apple 문서(Notarizing macOS software): 공증은 App Review 가 아니며 악성 콘텐츠 검사와 서명 검사를 하는 자동 시스템이다. 요구 사항은 Developer ID Application 인증서, Hardened Runtime, 보안 타임스탬프, `get-task-allow` 없음, 10.9 이상 SDK 링크다. Private API 사용 금지 조항은 없다.
- 이벤트 탭, `CGEvent.post`, AX 는 TCC 로만 제어되고 entitlement 가 없다.
- vslight 는 entitlement 파일 없이 `codesign --force --deep --options runtime --timestamp --sign "$IDENTITY"` 로 서명하고 공증한다.

구현 권장안
- entitlement 파일을 두지 않는다. Hardened Runtime 켬, App Sandbox 끔(샌드박스는 다른 앱 AX 제어와 IOKit 접근을 막는다).
- Apple Events(AppleScript, `System Events`)는 쓰지 않는다. 쓰면 `com.apple.security.automation.apple-events` entitlement 와 `NSAppleEventsUsageDescription` 이 필요해진다. 그 결과 Jitouch 의 Finder Quit(AppleScript)은 AX 로 Finder 창을 닫는 방식으로 바꾸고, Open File 의 `.scpt` 중 다른 앱을 제어하는 스크립트는 지원하지 않는다. Hardened Runtime 앱이 띄운 `osascript` 의 Apple Event 를 TCC 가 FourGesture 책임으로 보고 거부(-1743)할 것으로 예상하지만 미검증이다(`docs/memory/architecture.md` 2.5 절, 9절).
- vslight `release.yml` 의 서명·공증 단계를 그대로 재사용한다.
- 실제 Developer ID 서명·공증 제출은 인증서가 없어 미검증이다.

---

## h. 로그인 항목 (`SMAppService.mainApp`)

사실 (SDK `SMAppService.h`)
- `SMAppService.mainApp` 은 macOS 13+. 상태는 `notRegistered`, `enabled`, `requiresApproval`, `notFound`.
- `register()` 오류: 이미 등록 `kSMErrorAlreadyRegistered`, 사용자 거부 `kSMErrorLaunchDeniedByUser`, 서명 문제 `kSMErrorInvalidSignature`. 이 API 를 쓰는 앱은 코드 서명되어 있어야 한다.
- `SMAppService.openSystemSettingsLoginItems()` 로 로그인 항목 설정을 연다.

참고 프로젝트 vslight 에서 재사용할 패턴
- `Sources/App/AppModel.swift`
  - `LaunchAtLoginState` enum 이 `SMAppService.Status` 를 감싸고 `@unknown default` 를 `.notRegistered` 로 보낸다. `isOn` 은 `enabled || requiresApproval`. 상태별 라벨·설명·SF Symbol 을 enum 에 둔다(`notFound` 설명: `/Applications` 에 설치된 앱에서 등록 가능).
  - `setLaunchAtLogin(_:)`: `register()`/`unregister()` → 즉시 `refreshLaunchAtLoginState()` → `requiresApproval` 이면 `openSystemSettingsLoginItems()` → 400ms 뒤 한 번 더 새로고침(`loginRefreshTask` 로 이전 작업 취소). 실패 시 상태를 다시 읽고 `lastErrorMessage` 에 현지화 문구 + `error.localizedDescription`.
  - `refreshLaunchAtLoginState()` 는 실제 상태를 읽어 설정 저장소의 `launchAtLogin` 값을 맞춘다. 파일(설정)이 아니라 시스템 상태가 단일 출처다.
  - 깨어남·활성화 때 새로고침(`handleWake`, `handleActivate`).
  - `restartApp()`: `/usr/bin/open -n <bundlePath>` 실행 후 `terminate`.
- `Sources/Tools/Gestures/Features/Settings/GeneralSettingsView.swift` 의 `LaunchAtLoginSettingsView`
  - 로컬 `@State isOn` 과 모델 상태를 `onChange` 로 양방향 동기화하되 값이 다를 때만 호출해 루프를 막는다.
  - 상태 아이콘·라벨, "다시 확인", "앱 재시작", `requiresApproval` 일 때 "시스템 설정에서 승인" 버튼.
- `Sources/Tools/Gestures/Core/System/SystemLifecycle.swift`: `NSWorkspace` 알림을 `for await` 로 받는 `@MainActor` 클래스. FourGesture 는 여기에 `willSleepNotification` 과 세션 비활성 알림을 더하면 c3 의 처리를 그대로 얹을 수 있다.

구현 권장안: 위 세 파일의 구조를 FourGesture 이름으로 옮긴다. 실제 등록은 이 검증에서 실행하지 않았다(사용자 로그인 항목을 바꾸므로).

---

## i. 커서 아래 창과 AX 히트 테스트 (2026-12-13, 27.2)

설정 창 충돌(`docs/bug/settings-window-crash-2026-12-13.md`)을 고치며 스크래치 실행 파일로 확인했다. 실행 주체는 손쉬운 사용 권한이 있는 터미널이다. 다시 확인하는 방법은 아래 "프로브 실행 방법" 의 `probe-cursor-window.swift`.

사실
- 자기 프로세스로 가는 AX 요청은 같은 프로세스 안에서 호출 스레드로 처리된다. 시스템 전체 요소로 자기 창 위 지점을 히트 테스트하면, 백그라운드 큐에서 부를 때 자기 뷰의 `accessibilityHitTest(_:)` 가 메인이 아닌 스레드에서 불렸다. 충돌 보고서의 프레임(`_AXXMIGCopyElementAtPosition` → AppKit `CopyElementAtPosition` → `-[NSApplication accessibilityHitTest:]`)과 같다. 메인 스레드에서 부르면 메인 스레드에서 불렸고 죽지 않았다.
- 권한이 없을 때도 자기 프로세스 요청이 같은 방식으로 처리되는지는 확인하지 않았다(권한 없는 실행 주체에서 AX 를 부르면 손쉬운 사용 목록에 항목이 생길 수 있어서, b1).
- `NSWindow.windowNumber(at:belowWindowWithWindowNumber: 0)`(헤더: "the frontmost window that would be hit by a mouseDown") 는 `ignoresMouseEvents = true` 창을 건너뛴다. alpha 가 0.05 이상인 창은 잡고 0.02 이하인 창은 건너뛰었다. 좌표는 AppKit 전역 좌표(주 화면 왼쪽 아래 원점)다. 이 API 는 Swift 에서 MainActor 다(`NSWindow`).
- 새로 `orderFrontRegardless` 한 창은 같은 run loop 차례 안에서는 `windowNumber(at:)` 에 보이지 않는다. 다음 차례 이후(실험에서 50 ms 안)에 보인다.
- `CGWindowListCopyWindowInfo(.optionOnScreenOnly)` 는 앞에서 뒤 순서다. `kCGWindowBounds` 는 주 화면 왼쪽 위 원점 좌표다. 맨 앞쪽에 Dock 소유의 화면 크기 창(레이어 20, alpha 1)이 있는데 마우스를 통과시킨다. 창 목록에는 마우스 통과 여부가 없으므로, 목록을 좌표로 훑으면 모든 지점이 Dock 으로 나온다.
- 주 메뉴 막대는 앱 메뉴와 모든 상태 항목을 합쳐 Window Server(앱 아님, `NSRunningApplication` 없음) 소유의 레이어 24(`CGWindowLevelForKey(.mainMenuWindow)`) 창 하나다. 레이어 25(상태 표시줄) 창은 화면에 하나도 없었다. 시스템 전체 요소 히트 테스트는 메뉴 막대 오른쪽 절반을 40pt 간격으로 훑었을 때 앱 메뉴·빈 자리에서는 최전면 앱의 `AXMenuBar`·`AXMenuBarItem`, 상태 항목 자리에서는 그 항목 앱의 요소(최전면 앱 말고 pid 9가지)를 돌려주었다. 최전면 앱의 앱 요소로 물으면 모든 자리에서 그 앱의 `AXMenuBar` 가 나와 상태 항목을 가리지 못한다. Window Server pid 의 앱 요소로 물으면 `kAXErrorCannotComplete`(-25204)가 12 ms 안에 나온다.
- 앱 요소(`AXUIElementCreateApplication(pid)`) 히트 테스트는 그 앱의 창만 본다. 그 앱 창 위를 자기 창이 덮고 있어도 그 앱의 요소를 돌려주었다. 백그라운드 큐에서 불러도 다른 프로세스로만 간다.
- 화면을 10 x 8 로 나눈 80개 지점(메뉴 막대는 들지 않음) 중 자기 창이 아닌 79개에서 "시스템 전체 요소 히트 테스트" 와 "`windowNumber(at:)` 소유자 → 그 앱 요소 히트 테스트" 의 pid 와 역할이 모두 같았다. 다른 것은 위 메뉴 막대뿐이다.
- 화면 기록 권한이 없는 테스트 호스트에서 다른 프로세스 창 15개 모두 `kCGWindowOwnerPID`·`kCGWindowLayer`·`kCGWindowOwnerName` 이 있었고 `kCGWindowName` 은 2개에만 있었다. 그 시간의 `tccd` 로그에 서비스 요청 기록이 없었다(기본·info 수준으로 남은 로그만 봤다).
- 비용: `windowNumber(at:)` + 창 하나의 `CGWindowListCopyWindowInfo` + `NSRunningApplication(processIdentifier:)` 가 1회 약 0.3 ms.

구현 권장안(적용됨, `system-design.md` 3.1·10·12절)
- 자기 프로세스로 AX 요청을 보내지 않는다. 시스템 전체 요소 대신 `windowNumber(at:)` → 창 소유자 → 자기 프로세스면 멈춤 → 다른 프로세스의 앱 요소로 묻는다.
- 메뉴 막대(Window Server 소유)는 어느 앱 자리인지 모르는 곳으로 다룬다. 최전면 앱으로 보면 다른 앱 상태 항목까지 최전면 앱이 된다.

## j. 설정 창의 파일 패널·대화상자를 테스트 호스트에서 다루기 (2026-12-13, 27.2)

프리셋 패널을 실제 설정 창으로 확인하며(`docs/memory/ui-design.md` 8절의 `SettingsWindowPresetPanelTests`) 스크래치 앱(bundle id 가 다른 것)과 테스트 호스트로 확인했다. 합성 입력 post 없이 자기 프로세스 객체만 다룬다.

패널과 대화상자
- SwiftUI `fileImporter`·`fileExporter`·`confirmationDialog`·`alert` 는 그 뷰가 든 창에 시트로 붙는다(`NSWindow.attachedSheet`). 확인 대화상자와 알림은 `_NSAlertPanel` 시트이고 제목·문단은 `NSTextField`, 버튼은 `NSButton` 이다(취소 버튼의 key equivalent 는 Esc).
- 파일 패널은 비샌드박스 앱에서도 원격 패널이다. 객체는 프로세스 안의 `NSOpenPanel`·`NSSavePanel` 이지만 화면은 `com.apple.appkit.xpc.openAndSavePanelService` 의 원격 뷰다. `cancel(_:)` 은 동작하고 `ok(_:)` 는 `NSGenericException`("-[NSSavePanel ok:] : not implemented")을 던진다(열기 패널도 같다). 그래서 프로그램으로 "저장"·"열기" 를 누를 수 없다. 이 예외는 Swift 에서 잡히지 않고 실행 중인 Task 를 끝내므로 테스트에서 `ok(_:)` 를 부르지 않는다.
- 표시 뒤 `directoryURL` 을 바꿔도 원격 패널의 `url` 은 따라 바뀌지 않는다(헤더: "Can only be set during the configuration phase").
- 시작 폴더는 앱 도메인(persistent)의 `NSOSPLastRootDirectory` 를 따른다. 경로 문자열과 북마크 데이터 모두 원격·로컬 패널에서 동작했다. 인자 도메인(volatile)과 `NSNavLastRootDirectory` 는 무시됐다. 값이 없으면 `~/Documents` 다. 패널을 닫으면 이 키(원격은 북마크 데이터, 로컬은 경로 문자열)와 `NSNavPanelExpandedSizeForOpenMode` 를 앱 도메인에 쓴다. 테스트 호스트는 실제 앱과 bundle id 가 같아 사용자 앱의 도메인에 쓰게 되므로, 테스트는 이 키들을 미리 저장해 두었다 되돌린다.
- 인자 도메인 `NSUseRemoteSavePanel = NO` 를 프로세스가 패널을 처음 만들기 전에 두면 열기 패널만 로컬 패널(`NSLocalOpenPanel`, `NSOpenPanel` 의 하위 클래스가 아님)이 된다. 저장 패널은 계속 원격이고, 패널을 한 번 만든 뒤에는 바꿔도 소용없다. 로컬 열기 패널은 파일을 고를 수 있지만(`directoryURL` 에 파일 URL 을 주면 선택되고 `url` 은 파일 참조 URL `/.file/id=…` 로 돌아오며, "열기" 버튼은 꺼진 채라 `ok(_:)` 를 보내야 한다) 테스트 프로세스 안에서 사이드바를 읽다 iCloud Drive(`~/Library/Mobile Documents`) 접근이 거부되었고, 처음 뜨는 데 10초 넘게 걸린 적이 있으며, 같은 테스트의 두 번째 파일 선택이 자주 실패했다. 그래서 저장소 테스트에는 쓰지 않는다.
- 제목 막대가 있는 창은 화면 밖에 두어도 표시할 때와 시트를 붙일 때 화면 안으로 옮겨진다. 테스트는 창과 시트의 alpha 를 0 으로 둔다(시트는 찾은 직후라 아주 잠깐 보일 수 있다).

SwiftUI 컨트롤 누르기
- 프로세스 안에서 `NSHostingView.accessibilityChildren()` 을 불러도 SwiftUI 노드가 없다. 외부 접근성 클라이언트가 붙어 있거나 `NSApp` 의 `AXEnhancedUserInterface` 가 켜져야 노드(`AccessibilityNode`)가 생긴다. 테스트는 KVC 키 `accessibilityEnhancedUserInterface` 로 자기 프로세스에서만 켰다 끈다. 노드는 `NSAccessibilityProtocol` 을 따르지 않아 역할·레이블·값·자식은 KVC 로 읽고, `accessibilityPerformPress` 는 동적 호출로 부른다. 이것으로 SwiftUI 버튼 동작이 실행된다. 뷰에 직접 보낸 `mouseDown`·`mouseUp` 은 버튼을 누르지 못했다. 기본 스타일 SwiftUI 버튼은 `NSButton` 이 아니다.
- `Menu`(`.borderlessButton`)는 `NSPopUpButton` 하위 클래스이고 `Picker` 는 SwiftUI 자체 팝업(역할 `AXPopUpButton`)이다. press 하면 메뉴가 조금 뒤에 열리며 `NSMenu.didBeginTrackingNotification` 이 온다. 그 알림 안에서 `performActionForItem(at:)` 으로 항목을 고를 수 있다. 같은 알림 안에서 `cancelTracking()` 을 부르면 추적 세션이 덜 끝나, 다음 메뉴가 열리지 않거나 run loop 가 그 메뉴 추적 안에서 계속 돌아 테스트가 멈춘다. 다음 차례(MainActor Task)에 부르면 매번 닫혔다(연속 5회).

저장 이름의 확장자
- 헤더(`NSSavePanel.allowedContentTypes`): "If no extension is given by the user, the first preferred extension from the array will be used as the extension for the save panel."
- SwiftUI `fileExporter(contentTypes: [.json], defaultFilename: "FourGesture 프리셋")` 가 만든 저장 패널은 `allowedContentTypes = [public.json]`, `allowsOtherFileTypes = true`, `isExtensionHidden = false`, `canSelectHiddenExtension = false`, prompt·title "내보내기", 이름 칸 레이블 "다음으로 내보내기:" 였다.
- 스크래치 앱에서 SwiftUI 가 로컬 저장 패널을 쓰게 했을 때(실험 전용으로 `NSSavePanel` 할당을 비공개 클래스 `NSLocalSavePanel` 로 바꿈) 이름 칸이 "FourGesture 프리셋.json" 이 되었고, `ok(_:)` 뒤 SwiftUI 가 "FourGesture 프리셋.json" 을 썼으며, 그 파일을 `fileImporter` 로 고르자 확인 대화상자가 떴다. 같은 설정을 직접 준 원격 패널은 표시 뒤 `url` 이 "FourGesture 프리셋.json" 으로 바뀌었다. SwiftUI 가 띄운 원격 패널은 `url` 을 끝내 갱신하지 않아(처음 계산한 확장자 없는 값 그대로), 실제 원격 패널에서 "저장" 을 눌렀을 때의 이름은 확인하지 못했다.

---

## 프로브 실행 방법

`docs/utils/probe-multitouch.swift` 는 읽기 전용 프로브다. 이벤트를 post 하지 않고 이벤트 탭도 만들지 않는다.

```sh
swiftc -swift-version 6 -O -o "${TMPDIR:-/tmp}/probe-multitouch" docs/utils/probe-multitouch.swift
"${TMPDIR:-/tmp}/probe-multitouch" 10
"${TMPDIR:-/tmp}/probe-multitouch" 10 "${TMPDIR:-/tmp}/probe-result.txt"
"${TMPDIR:-/tmp}/probe-multitouch" 10 --permissions
```

- 첫 인자는 캡처 초(기본 5), 둘째 인자는 결과 파일 경로(선택). 컴파일 없이 `swift -swift-version 6 docs/utils/probe-multitouch.swift 10` 도 동작한다.
- 캡처하는 동안 트랙패드에 손가락 1~3개를 올리고 움직여야 프레임이 기록된다. 결과의 `firstNonEmptyFrame` 에 스레드 이름, 디코드한 필드, 첫 레코드 96바이트 hex 가 나온다. `recordFieldMismatch` 는 레코드의 frame·timestamp 가 콜백 인자와 다른 프레임 수이며 0 이어야 레이아웃이 맞다.
- `--permissions` 는 권한 조회를 추가한다. 권한이 없는 실행 주체에서 이 조회를 하면 손쉬운 사용 목록에 꺼진 항목이 생길 수 있다(b1). 터미널에서 실행하면 결과는 터미널 앱의 권한이다.
- `mainRunLoopHadNoSources=false` 는 메인 런루프에 소스가 있었다는 뜻일 뿐이다. 콜백 스레드는 `firstNonEmptyFrame` 의 스레드 정보로 판단한다.

`docs/utils/probe-cursor-window.swift` 는 i절의 커서 아래 창 프로브다. 화면 왼쪽 아래(Dock 위)에 작은 창과 마우스를 통과시키는 반투명 빨간 패널을 1초 안쪽 동안 띄운다. 이벤트를 post 하지 않고 커서를 옮기지 않으며 다른 앱에는 읽기만 한다.

```sh
swiftc -swift-version 6 -parse-as-library -o "${TMPDIR:-/tmp}/probe-cursor-window" docs/utils/probe-cursor-window.swift
"${TMPDIR:-/tmp}/probe-cursor-window" windows
"${TMPDIR:-/tmp}/probe-cursor-window" in-process
"${TMPDIR:-/tmp}/probe-cursor-window" compare
```

- `windows`: 권한 없이 동작한다. 기대: "window only" 와 "window under overlay" 가 같은 자기 창, "overlay only" 는 그 아래 다른 앱 창.
- `in-process`, `compare`: 손쉬운 사용 권한이 있는 터미널에서 실행한다. 권한 없는 실행 주체에서 부르면 손쉬운 사용 목록에 항목이 생길 수 있다(b1). `in-process` 기대: 메인 스레드 줄은 `true`, 백그라운드 큐 줄은 `false`(자기 프로세스 요청이 호출 스레드에서 처리됨). `compare` 기대: `differing=0`, `menu bar` 줄의 창 소유자는 Window Server 하나이고 시스템 전체 요소의 pid 는 여러 개(상태 항목 앱들).

## 미검증 사항

1. 실제 터치 프레임. 이번 검증의 캡처(5초 ×3, 180초 ×2, 120초 ×1) 모두 프레임 0개. 3단계 통합 때(2026-12-12) 원본 프로브를 20초 다시 실행했지만 역시 기기 1개 등록·시작·중지 성공, 프레임 0개였다. 따라서 `Sources/Tools/Gestures/Core/Multitouch` 의 변환(좌표 그대로, 상태 0~7 헤더 순서, 콜백 진입 `systemUptime`)은 여전히 대조하지 못했다. 같은 시간 수동 탭에서 비연속 스크롤만 관찰되어 외부 포인팅 장치 사용으로 판단한다. 따라서 다음이 모두 미검증이다: 콜백 호출 스레드 이름, 필드 값 범위(정규화 좌표 0~1 여부, y 축 방향), 상태 값 순서, 절대 좌표 단위, timestamp 기준, 실제 프레임 속도, 마지막 빈 프레임.
2. 권한 없는 앱에서 프레임이 실제로 오는지(b2). 1번과 함께 프로브를 `.app` 으로 감싸 실행하고 터치해야 확정된다.
3. macOS 26 실기 동작 전부(심볼, `Apps.app` 존재, Dock 알림 이름).
4. `CoreDockSendNotification` 과 `Mission Control.app` 인자 실행의 실제 동작(화면을 바꾸므로 실행하지 않음).
5. 미디어 키, 가운데 클릭, Home/End 등 모든 이벤트 post 동작(post 금지).
6. AX 로 창 위치·크기·전체 화면을 실제로 바꾸는 동작과 좌표 변환(읽기만 함).
7. 잠자기·깨우기 뒤 콜백 중단 여부와 재생성 필요성(c3).
8. Magic Trackpad 연결·해제 알림, 외장 기기의 `MTDeviceIsBuiltIn`·`DeviceUsagePairs`·Family ID 값.
9. MT 프레임과 클릭 이벤트의 도착 순서·간격(e1).
10. 찾아보기·스마트 확대 등 시스템 제스처 이벤트를 활성 탭에서 버릴 수 있는지(e2).
11. 트랙패드 설정 키의 0 이 아닌 값 세부 의미(e2).
12. 권한 철회 시 탭을 먼저 끄는 완화책의 효과(b3). 3단계 리뷰 수정에서 탭은 인식이 켜져 있고 트랙패드가 있을 때만 두고, 설치 동안에는 MainActor 와 무관한 utility 큐에서도 1초마다 권한을 읽어 바로 제거하게 했다(`system-design.md` 3.5, 8절). 효과 자체는 여전히 실기 확인 항목이다.
13. 설정 화면 deep link URL 두 개의 실제 동작.
14. Developer ID 서명·공증 제출 결과(인증서 없음).
15. `MTDeviceStop` 이 콜백 스레드 종료를 기다리는지. 기다리지 않는다고 가정하고 refcon 객체를 앱 수명으로 두면 결과와 무관하게 안전하다. 3단계 리뷰의 스크래치 프로브(8초, 3회)에서 유휴 상태에서는 기다리는 것으로 보였다: 스레드 수가 시작 뒤 3→4, `MTDeviceStop` 반환 직후 3, 기기 retain 수도 원래대로 돌아왔다. 터치 중 정지는 미확인이다.

## 이 검증이 남긴 시스템 상태

- 스크래치 디렉터리의 `MTProbe.app`(bundle id `com.bhs.fourgesture.mtprobe`)을 실행한 결과 `tccd` 가 이 ID 의 손쉬운 사용 항목을 `Modify` 했다. 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용 목록에 꺼진 "MTProbe" 항목이 남아 있을 수 있다. 권한은 부여되지 않았다. 지우려면 사용자가 그 목록에서 항목을 제거하거나 `tccutil reset Accessibility com.bhs.fourgesture.mtprobe` 를 직접 실행한다.
- 2026-12-13 프리셋 패널 확인(j절): 스크래치 앱 `com.example.panelprobe`, `…panelprobe2`·`3`·`4` 의 설정 파일이 `~/Library/Preferences` 에 남았다(앞의 것에 패널 상태 키 2개, 나머지는 빈 파일). 앱 도메인 `com.bhs.fourgesture` 에는 개발 중 멈춘 테스트 실행이 남긴 `NSNavPanelExpandedSizeForOpenMode`(열기 패널 크기) 하나가 있다. 그 이후 테스트는 실행 전후 도메인이 같았다. FourGesture 는 `UserDefaults` 에 자기 값을 쓰지 않으므로 이 도메인에는 AppKit 의 화면 상태만 있다. 첫 실행 전 도메인 내용은 기록하지 않았다(첫 실행 직후 비어 있었다).

## 출처

- Apple 개발자 문서: [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [Disable Library Validation Entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.cs.disable-library-validation), [Hardened Runtime](https://developer.apple.com/documentation/security/hardened-runtime)
- Apple 개발자 포럼: [System input becomes unresponsive when Accessibility permission is revoked while a CGEventTap is active](https://developer.apple.com/forums/thread/844416) (본문 확인). [How to make app appear in Input Monitoring permissions list](https://developer.apple.com/forums/thread/828052) 는 요청 제한(HTTP 429)으로 본문을 열지 못했고 웹 검색 요약으로만 확인했다.
- MIT 라이선스 공개 선언: [Kyome22/OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport) `OpenMTInternal.h`, `OpenMTManager.m`; [mhuusko5/M5MultitouchSupport](https://github.com/mhuusko5/M5MultitouchSupport) `M5MTDefinesInternal.h`, `M5MultitouchManager.m`. 선언 대조용으로만 읽었고 코드는 옮기지 않았다. GPL-3.0 인 MiddleClick 은 읽지 않았다.
- SDK 헤더: `CoreGraphics/CGEvent.h`, `CGEventTypes.h`, `CGWindow.h`, `AppKit/NSWindow.h`(`windowNumberAtPoint:belowWindowWithWindowNumber:`), `HIServices/AXUIElement.h`, `AXAttributeConstants.h`, `IOKit/hidsystem/ev_keymap.h`, `IOLLEvent.h`, `HIToolbox/Events.h`, `AppKit/NSEvent.h`, `ServiceManagement/SMAppService.h`
- 런타임 바이너리 분석: `dyld_info` 로 `MultitouchSupport`, `Mission Control.app`, `Apps.app`
