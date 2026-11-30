# Magic Clip: 에이전트용 코드 지도

화질(VMAF)을 지키며 영상 용량을 줄이는 macOS 앱. 사용자 문서는 README.md.

## 먼저 읽는 법

- 모든 Swift 파일의 첫 줄은 그 파일의 역할 요약이다. 전체 지도는 이 한 줄로 본다:
  `for f in $(find Sources -name '*.swift' | sort); do echo "$f: $(head -1 $f)"; done`
- 파일을 통째로 읽기 전에 아래 "어디를 고치나"로 대상을 좁힌다. 파일은 모두 130줄 이하다.
- 파일을 추가하거나 역할을 바꾸면 첫 줄 요약과 이 문서의 표를 함께 고친다. 둘이 어긋나면 지도가 거짓말을 한다.

## 구조

두 모듈. 앱(`MagicClip`)은 코어(`MagicClipCore`)의 공개 API(`compress`, `Tools`, `Mode`, `Outcome`, `Stage`, `EncodeProgress`, `threadBudget`, `maxCPULimit`)만 쓴다.

```
Sources/MagicClipCore/        UI 없음. 외부 도구는 ffmpeg·ffprobe만 호출
  Pipeline/   compress(): 분석 → 탐색 → 인코딩 → 검증 → 이름 변경 순서만. 앱에 주는 결과 타입
  Analyze/    ffprobe 모델, 인코딩 여부·출력 컨테이너·GOP 결정
  Search/     목표 VMAF를 만족하는 가장 압축된 품질값 찾기(판정·샘플·VMAF·실행)
  Encode/     인코더 인자(탐색과 최종 인코딩이 공유), 최종 인코딩 실행·진행률
  Verify/     결과 수락 기준(크기·프레임·해상도·스트림), 전체 디코드 검사
  Tools/      도구 위치·버전, 프로세스 실행(CPUGovernor에 등록), ffprobe 호출, CPU 한도
Sources/MagicClip/            SwiftUI 앱
  App/        장면, 수명 주기(창 닫아도 메뉴 막대에 남음, 종료 전 정리)
  Model/      대기열(Queue), 설정 키
  Views/      메인 창, 목록 행, 메뉴 막대, 설정 창, 모드 안내 문구
```

규칙: 판정은 순수 함수(`Search/QualitySearch.swift`, `Verify/Verification.swift`, `Analyze/Routing.swift`)에, 도구 호출은 `Tools+*.swift` 확장에 둔다. 순수 함수는 단위 테스트로 잠그고, 도구 호출은 실제 ffmpeg가 필요한 `PipelineTests`가 맡는다.

## 어디를 고치나

| 하려는 일 | 파일 |
|---|---|
| 목표 VMAF, VMAF 모델·업스케일 규칙 | `Search/VMAF.swift` |
| 품질값 탐색 순서·종료 조건(ab-av1 0.12 규칙) | `Search/QualitySearch.swift`, 테스트 `SearchTests.swift` |
| 샘플 위치·길이 | `Search/Sampling.swift` |
| 인코더 옵션(VT·SVT-AV1 인자) | `Encode/EncoderSettings.swift` |
| 크기 기준(85%)·검증 항목 | `Verify/Verification.swift` |
| HDR·DV 스킵, 출력 컨테이너·이름 | `Analyze/Routing.swift` |
| ffmpeg 찾는 경로·최소 버전·필수 라이브러리 | `Tools/Tools.swift` |
| CPU 한도(상한 70%) | 실제 상한 `Tools/CPUGovernor.swift`(CPU 시간 측정 + SIGSTOP/SIGCONT), 보조 스레드 수 `Tools/CPULimit.swift`, 설정 UI `Views/SettingsView.swift` |
| 동시 처리 수, 원본 휴지통 이동 | `Model/Queue.swift` |
| 창 닫기·종료 동작 | `App/AppDelegate.swift` |

## 지켜야 할 것

- 화면에 보이는 문자열은 한국어 원문이 키다. 새 문자열을 넣으면 `assets/en.lproj/Localizable.strings`에 영어를 더한다. 빠지면 `scripts/bundle.sh`가 멈춘다.
- 탐색 판정은 ab-av1과 같은 결과를 내야 한다. `nextStep`을 고치면 `SearchTests`의 기록된 탐색 순서가 깨지지 않는지 본다.
- 원본 파일은 검증을 통과하기 전에는 건드리지 않는다. 실패·취소 시 임시 파일과 `.part`를 지운다(`Pipeline/Pipeline.swift`의 defer).

## 명령

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift build -j 4                       # CPU를 다 쓰지 않게 병렬 작업 수를 제한
swift test --skip PipelineTests        # 단위 테스트만(빠름, 인코딩 없음)
swift test                             # 실제 ffmpeg 인코딩 포함. CPU를 오래 쓴다
./scripts/bundle.sh                    # Magic Clip.app (번역 누락 검사 포함)
```
