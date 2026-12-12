# 버전 정책

## 1. 규칙

버전 번호와 빌드 번호에 숫자 `4`를 절대 포함하지 않는다.

- `MARKETING_VERSION` (예: `0.1.0`)
- `CURRENT_PROJECT_VERSION` (예: `1`, `2`, `3`, `5`, ...)
- Git 태그 (예: `v0.1.0`)
- GitHub Release 제목과 본문의 버전 표기

첫 릴리스는 `0.1.0`(빌드 `1`)이다. `project.yml`의 값이 기준이고, 릴리스 워크플로는 빌드 때 `MARKETING_VERSION`과 `CURRENT_PROJECT_VERSION`을 계산한 값으로 덮어쓴다.

## 2. 다음 버전 계산

`.github/workflows/release.yml`의 `Compute next version` 단계가 가장 최근 `v*` 태그에서 다음 버전을 계산한다. 태그가 없으면 `0.1.0`이다.

| 현재 | 다음 patch | 다음 minor | 다음 major |
| --- | --- | --- | --- |
| `0.1.0` | `0.1.1` | `0.2.0` | `1.0.0` |
| `0.1.3` | `0.1.5` | `0.2.0` | `1.0.0` |
| `0.3.0` | `0.3.1` | `0.5.0` | `1.0.0` |
| `0.39.0` | `0.39.1` | `0.50.0` | `1.0.0` |
| `1.3.13` | `1.3.15` | `1.5.0` | `2.0.0` |
| `3.0.0` | `3.0.1` | `3.1.0` | `5.0.0` |

patch가 `3` 다음이면 `4`를 건너뛰고 `5`로 간다. minor가 `39` 다음이면 `40`부터 `49`까지 모두 금지되므로 `50`으로 간다. major 증가도 `4`가 들어가면 건너뛴다.

빌드 번호는 GitHub Actions의 `GITHUB_RUN_NUMBER`이고 `4`가 들어 있으면 `4`가 사라질 때까지 올린다.

## 3. 릴리스 절차

1. `project.yml`의 `MARKETING_VERSION`과 `CURRENT_PROJECT_VERSION`에 `4`가 없는지 `bash Scripts/check-version.sh`로 확인한다.
2. Release 워크플로를 `workflow_dispatch`로 실행하고 `patch`, `minor`, `major` 중 하나를 고른다.
3. 워크플로가 버전 검사, 패키지 테스트, 앱 빌드와 테스트를 실행한다.
4. Release 빌드를 만들고 Developer ID로 서명한 뒤 공증(`notarytool submit --wait`)과 `stapler`를 수행한다.
5. ZIP과 SHA256 파일을 만들고 draft 릴리스를 만든다. 태그는 draft를 게시할 때 만들어진다.
6. 다른 Mac에서 확인한 뒤 draft를 게시한다.

릴리스 본문은 `docs/release-notes/v<버전>.md`가 있으면 그 내용 전체를 쓰고, 없으면 Git 로그로 만든다. 노트 파일에는 서명 상태와 SHA256 자리표시자가 있으므로 draft 본문에서 실제 값으로 바꾼 뒤 게시한다. 서명과 공증 값 준비는 `docs/RELEASE.md`(영어)에 있다.

## 4. 검사 스크립트

```bash
bash Scripts/check-version.sh
```

`project.yml`에서 버전을 읽어 `4`가 있으면 exit 1로 실패한다. CI와 릴리스 워크플로가 같은 스크립트를 실행한다.
