# Magic Clip

해상도와 화질(VMAF 기준)을 유지하면서 영상 파일 용량을 줄이는 macOS 앱.

저장 공간을 아끼고 싶은 모든 사람을 위해 공익 목적으로 만든 오픈소스 프로젝트다. 누구나 무료로 쓰고, 고치고, 다시 배포할 수 있다.

- 파일이나 폴더를 창에 끌어다 놓고 "시작"을 누르면 된다.
- 결과는 원본 옆에 `이름-pressed.확장자`로 저장한다.
- 검증까지 통과한 경우에만 원본을 휴지통으로 옮긴다. 창 아래 토글로 끌 수 있다. 휴지통을 비워야 디스크가 비워진다.
- 충분히 줄지 않거나(원본의 85% 초과) 검증에 실패하면 원본을 그대로 둔다.

## 요구 사항

- Apple Silicon Mac, macOS 14 이상
- ffmpeg 8.1 이상 (`libsvtav1`, `libvmaf` 포함. Homebrew 9.1에서 테스트)

## 설치

### Homebrew (권장)

[Homebrew](https://brew.sh)가 있다면 터미널에 한 줄이면 된다. 앱과 필요한 ffmpeg가 함께 설치된다.

```sh
brew install --cask dunn-kim/tap/magic-clip
```

업데이트는 `brew upgrade --cask magic-clip`.

### DMG

1. 터미널에서 ffmpeg를 설치한다: `brew install ffmpeg`
2. [Releases](https://github.com/Dunn-Kim/magic-clips/releases/latest)에서 `Magic-Clip-버전.dmg`를 받아 열고, `Magic Clip`을 `Applications` 폴더로 끌어다 놓는다.

### 처음 열 때

어느 방법으로 설치하든 처음 열면 "열 수 없음" 경고가 뜬다. 경고를 닫고 **시스템 설정 → 개인정보 보호 및 보안**에서 맨 아래 **"그래도 열기"**를 누른다. 한 번만 하면 된다.

앱이 Apple 공증을 받지 않아서 생기는 절차다(공증에는 연 99달러 개발자 계정이 필요하다). 터미널이 편하다면 대신 이렇게 해도 된다.

```sh
xattr -dr com.apple.quarantine "/Applications/Magic Clip.app"
```

도구가 없거나 ffmpeg가 낮은 버전이거나 `libvmaf`·`libsvtav1` 없이 빌드됐으면 앱 창 위에 빨간 글씨로 설치 명령을 알려 준다(선택해서 복사할 수 있다).

### 소스에서 빌드

Xcode가 있어야 한다(SwiftUI 매크로 플러그인이 Command Line Tools에 없다).

```sh
git clone https://github.com/Dunn-Kim/magic-clips.git && cd magic-clips
brew install ffmpeg
./scripts/bundle.sh && cp -R "Magic Clip.app" /Applications/
```

업데이트는 `git pull` 후 마지막 줄을 다시 실행한다.

앱은 ffmpeg·ffprobe가 함께 있는 폴더를 `/opt/homebrew/bin`(Homebrew) → `/opt/local/bin`(MacPorts) → `/usr/local/bin` 순서로 찾는다. 다른 곳에 설치했다면 `Sources/MagicClipCore/Tools.swift`의 `binDir`에 경로를 더한다.

## 사용법

1. 모드를 고른다. 모드 옆 `!` 아이콘에 마우스를 올리면 그 모드의 변환 손실을 볼 수 있다.
2. 파일이나 폴더를 창에 끌어다 놓거나 "파일 추가…"(⌘O)로 고른다. 폴더는 안의 영상 파일(하위 폴더 포함)로 펼쳐진다.
3. "시작"을 누른다. 목록 위에 대기·완료 수와 전체 진행률이, 파일마다 진행률 막대와 속도계(초당 프레임 수, 실시간 대비 배속, 남은 시간)가 나온다.
4. "기록 지우기"는 끝난 항목을 목록에서만 지운다. 파일은 건드리지 않는다.
5. 창을 닫아도(빨간 X, ⌘W) 앱은 메뉴 막대 아이콘으로 남아 작업을 계속한다. 아이콘을 누르면 진행 상황과 "창 열기"·"종료"가 나온다. 완전히 끝내려면 ⌘Q나 메뉴 막대의 "종료"를 쓴다. 진행 중인 작업은 취소하고 임시 파일을 지운 뒤 종료한다.

설정(창이 열려 있을 때 Magic Clip → 설정…, ⌘,)에서 CPU 사용 한도(70%·50%·25%, 기본 70%)를 정할 수 있다. 모든 코어를 계속 채워 Mac이 버벅이지 않도록 70%를 넘지 않는다. ffmpeg가 실제로 쓴 CPU 시간을 0.1초마다 재서 한도를 넘으면 잠깐 멈추는 방식이라, 탐색·인코딩 시간은 그만큼 늘어난다. 처리 중인 파일에는 다음 파일부터 적용된다. 언어(시스템 설정·한국어·English)도 여기서 고르며, 앱을 다시 열면 적용된다. 시스템 설정 → 일반 → 언어 및 지역의 앱별 언어와 같은 값이다. 한국어·영어가 아닌 시스템 언어에서는 영어로 보인다.

| 모드 | 인코더 | 비고 |
|---|---|---|
| 빠름 | `hevc_videotoolbox` (Main 10, B-frame 2, 키프레임 10초) | 두 파일을 함께 처리한다. 이미 효율적인 소스는 대부분 "절감 부족"으로 스킵된다 |
| 고압축 | `libsvtav1` preset 4, tune VQ, variance boost, QM | 하나씩 처리한다. 느리다. 4K 영화는 몇 시간 걸릴 수 있다 |

빠름 모드의 하드웨어 인코딩은 CPU를 1코어쯤만 써서, 남는 코어로 다음 파일의 탐색·검증을 돌린다. SVT-AV1은 혼자서 모든 코어를 쓴다.

## 동작

1. **분석**: ffprobe로 스트림을 읽는다. 다음은 스킵한다: HDR(PQ/HLG), Dolby Vision, 비디오 스트림이 1개가 아닌 파일, 알 수 없는 스트림, 이름이 `-pressed`로 끝나는 파일(이미 압축한 결과물).
2. **탐색**: 샘플(12분마다 20초, 짧은 영상은 전체)의 평균 VMAF v1(4프레임마다 계산) ≥ 96(목표 95 + 마진 1)을 만족하는 가장 압축된 값을 보간 이분 탐색으로 찾는다. 규칙은 [ab-av1](https://github.com/alexheretic/ab-av1) crf-search와 같지만, 품질값마다 ffmpeg 한 번으로 인코딩과 VMAF를 동시에 돌리고(loopback decoder) 원본은 VideoToolbox로 디코드해서 CPU가 쉬는 구간 없이 더 빨리 끝난다.
3. **크기 기준**: 비디오 외 스트림은 그대로라고 보고 파일 전체 크기를 예측한다. 원본의 85%를 넘으면 인코딩하지 않는다.
4. **인코딩**: 비디오만 재인코딩하고 오디오·자막·챕터·첨부·커버 아트는 copy한다. 컨테이너는 입력과 같다(MOV+AV1만 MP4, MP4/MOV가 아닌 입력은 MKV). 데이터 스트림(타임코드 등)은 버리고 결과에 표시한다.
5. **검증**: 전체 디코드 오류, 화면상 해상도(회전 반영), 프레임 수, 길이(±2초), 스트림 수, 실제 크기 ≤ 85%를 확인한다. 통과하면 임시 파일을 최종 이름으로 바꾸고 원본의 생성·수정 날짜를 복사한 뒤, 토글이 켜져 있으면 원본을 휴지통으로 옮긴다.

실패하거나 취소하면 임시 파일을 지운다. 인코딩 중에는 Mac의 유휴 잠자기를 막는다.

## 한계

- VMAF 96은 검증된 "눈으로 구분 불가" 기준이 아니다. 자기 콘텐츠로 원본과 비교해 보고 조정할 것 (`Sources/MagicClipCore/Encoding.swift`의 `minVMAF`).
- HDR(PQ·HLG)·Dolby Vision 파일은 처리하지 않는다. SDR용 VMAF는 HDR에서 의미 있는 값을 내지 않고, HDR-VMAF는 아직 libvmaf 정식 릴리스와 Homebrew 빌드(zimg 필요)에 없다. 들어오면 고압축 모드부터 지원할 계획이다(삼성 HDR10+의 동적 메타데이터는 빠지고 HDR10 정적 메타데이터는 남는다).
- MOV 입력의 커버 아트는 ffmpeg mov muxer가 쓰지 못해 검증에서 실패하고 원본이 유지된다.
- 디스크 공간 검사는 파일별이다. 두 파일을 함께 처리하다 공간이 모자라면 한쪽이 실패하고 원본은 그대로 남는다.

조사 근거: `reports/시각적 무손실 영상 압축 기술.md`

## 개발

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test                 # ffmpeg가 있으면 실제 인코딩 테스트도 돈다
./scripts/bundle.sh        # Magic Clip.app 생성. 버전은 이 스크립트의 Info.plist에 있다
./scripts/dmg.sh           # 배포용 Magic-Clip-버전.dmg 생성
```

코드 구조와 "무엇을 어디서 고치나"는 [AGENTS.md](AGENTS.md)에 있다.

화면에 보이는 문자열은 소스 코드의 한국어가 키다. 새 문자열을 넣으면 `assets/en.lproj/Localizable.strings`에 영어 번역을 더한다. 빠지면 `bundle.sh`가 그 키를 출력하고 멈춘다(보간은 `%lld`·`%@` 같은 형식 지정자로 바뀐 형태).

## 기여

버그 제보, 기능 제안, 풀 리퀘스트 모두 환영한다. [Issues](https://github.com/Dunn-Kim/magic-clips/issues)에 남기거나 PR을 보내면 된다. 코드를 바꿨다면 `swift test`가 통과하는지 확인해 주길 바란다.

## 라이선스

[MIT](LICENSE). 저작권 표시와 라이선스 문구만 남기면 상업적 사용·수정·재배포 모두 자유롭다.

Magic Clip은 ffmpeg를 포함하지 않고, 사용자가 설치한 실행 파일을 호출만 한다. ffmpeg는 빌드 구성에 따라 LGPL 또는 GPL 라이선스를 따른다(Homebrew 빌드는 `--enable-gpl --enable-version3`이라 GPLv3). 품질 탐색 규칙은 ab-av1(MIT)을 참고해 옮겼다. ffmpeg를 앱 안에 넣어 배포하려면 그 라이선스 의무를 따로 지켜야 한다.
