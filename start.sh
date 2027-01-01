#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="b-tool"
PROJECT="BTool"
LOG_SUBSYSTEM="com.bhs.btool"
DERIVED_DATA="$ROOT/build"
POLL_INTERVAL_SECONDS=0.2
QUIT_TIMEOUT_POLLS=25
LAUNCH_TIMEOUT_POLLS=50

CONFIGURATION="Debug"
SHOULD_BUILD=true
SHOULD_STREAM_LOGS=false
SIGN_IDENTITY="${BTOOL_SIGN_IDENTITY:-}"

usage() {
    echo "사용법: ./start.sh [옵션]"
    echo "  b-tool 을 빌드하고, 실행 중인 사본을 끝낸 뒤 새 빌드를 연다."
    echo ""
    echo "  --release    Release 빌드로 실행한다 (기본은 Debug)"
    echo "  --no-build   빌드와 서명을 건너뛰고 이미 있는 앱을 다시 연다"
    echo "  --adhoc      키체인의 서명 인증서를 쓰지 않고 ad-hoc 으로 서명한다"
    echo "  --logs       실행한 뒤 앱 로그를 계속 보여 준다 (Ctrl+C 로 끝낸다. 앱은 계속 실행된다)"
    echo "  -h, --help   이 도움말"
    echo ""
    echo "  서명: 키체인에 Developer ID Application 또는 Apple Development 인증서가 있으면 그것으로 서명한다."
    echo "    이때는 다시 빌드해도 손쉬운 사용 권한이 유지된다. 없으면 ad-hoc 으로 서명하고,"
    echo "    빌드할 때마다 시스템 설정에서 권한을 지웠다가 다시 줘야 한다."
    echo "    BTOOL_SIGN_IDENTITY 로 인증서 이름을 직접 정할 수 있다."
    echo "  산출물: build/Build/Products/<구성>/$APP_NAME.app"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --release)
            CONFIGURATION="Release"
            ;;
        --no-build)
            SHOULD_BUILD=false
            ;;
        --adhoc)
            SIGN_IDENTITY="-"
            ;;
        --logs)
            SHOULD_STREAM_LOGS=true
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "알 수 없는 옵션: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

APP="$DERIVED_DATA/Build/Products/$CONFIGURATION/$APP_NAME.app"
EXECUTABLE="$APP/Contents/MacOS/$APP_NAME"

if [ "$SHOULD_BUILD" = true ]; then
    if ! command -v xcodegen >/dev/null; then
        echo "xcodegen 이 없다: brew install xcodegen" >&2
        exit 1
    fi
    if [ -z "$SIGN_IDENTITY" ]; then
        SIGN_IDENTITY="$(security find-identity -v -p codesigning \
            | sed -nE 's/.*"((Developer ID Application|Apple Development): [^"]+)".*/\1/p' \
            | head -n1)"
        SIGN_IDENTITY="${SIGN_IDENTITY:--}"
    fi

    if [ ! -d "$ROOT/Driver/build/VSLightAudioDriver.driver" ]; then
        echo "오디오 드라이버 빌드"
        "$ROOT/Scripts/build-driver.sh" >/dev/null
    fi
    echo "빌드: $CONFIGURATION"
    xcodegen generate --spec "$ROOT/project.yml" --quiet
    xcodebuild -project "$ROOT/$PROJECT.xcodeproj" -scheme "$PROJECT" \
        -configuration "$CONFIGURATION" -derivedDataPath "$DERIVED_DATA" \
        -destination "platform=macOS,arch=$(uname -m)" \
        CODE_SIGNING_ALLOWED=NO -quiet build

    if [ "$SIGN_IDENTITY" = "-" ]; then
        echo "서명: ad-hoc (손쉬운 사용 권한을 지웠다가 다시 줘야 한다)"
    else
        echo "서명: ${SIGN_IDENTITY%%:*}"
    fi
    "$ROOT/Scripts/sign-app.sh" "$APP" "$SIGN_IDENTITY" --timestamp=none
fi

if [ ! -x "$EXECUTABLE" ]; then
    echo "앱이 없다: $APP (--no-build 를 빼고 다시 실행한다)" >&2
    exit 1
fi

if pgrep -x "$APP_NAME" >/dev/null; then
    echo "실행 중인 $APP_NAME 종료"
    pkill -x "$APP_NAME" || true
    REMAINING_POLLS=$QUIT_TIMEOUT_POLLS
    while pgrep -x "$APP_NAME" >/dev/null; do
        if [ "$REMAINING_POLLS" -le 0 ]; then
            echo "실행 중인 $APP_NAME 가 끝나지 않는다. 직접 종료한 뒤 다시 실행한다" >&2
            exit 1
        fi
        REMAINING_POLLS=$((REMAINING_POLLS - 1))
        sleep "$POLL_INTERVAL_SECONDS"
    done
fi

open "$APP"

REMAINING_POLLS=$LAUNCH_TIMEOUT_POLLS
until pgrep -x "$APP_NAME" >/dev/null; do
    if [ "$REMAINING_POLLS" -le 0 ]; then
        echo "$APP_NAME 가 실행되지 않았다. --logs 로 로그를 확인한다" >&2
        exit 1
    fi
    REMAINING_POLLS=$((REMAINING_POLLS - 1))
    sleep "$POLL_INTERVAL_SECONDS"
done

RUNNING_PID="$(pgrep -x "$APP_NAME" | head -n1)"
RUNNING_EXECUTABLE="$(ps -o comm= -p "$RUNNING_PID")"
if [ "$RUNNING_EXECUTABLE" != "$EXECUTABLE" ]; then
    echo "다른 사본이 실행 중이다: $RUNNING_EXECUTABLE" >&2
    exit 1
fi
echo "실행 중: pid $RUNNING_PID, $APP"

if [ "$SHOULD_STREAM_LOGS" = true ]; then
    exec /usr/bin/log stream --level debug --predicate "subsystem == \"$LOG_SUBSYSTEM\""
fi
