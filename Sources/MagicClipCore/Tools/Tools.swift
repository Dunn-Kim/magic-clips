// 외부 도구(ffmpeg·ffprobe) 위치와 버전 확인. 실행은 ProcessRunner, 단계별 호출은 각 폴더의 Tools+*.swift.

import Foundation

/// 번들하지 않고 사용자가 설치한 Homebrew ffmpeg를 쓴다(ffmpeg는 Homebrew 라이브러리에 링크돼 있어 앱에 넣을 수 없다).
public struct Tools: Sendable {
    var ffmpeg = binDir.appending(path: "ffmpeg")
    var ffprobe = binDir.appending(path: "ffprobe")
    /// 파일 하나가 쓸 CPU 스레드 수(`threadBudget`). nil이면 모든 코어.
    public var threads: Int?

    public init() {}

    /// 실행할 수 없는 이유. 문제가 없으면 nil.
    public func problem() async -> String? {
        // Homebrew 폴더를 먼저 찾으므로, 다른 곳의 ffmpeg가 모자라도 이 명령으로 해결된다. 설치된 구버전은 업그레이드한다.
        let fix = String(localized: "터미널에서 설치하세요: brew install ffmpeg")
        for tool in [ffmpeg, ffprobe] where !FileManager.default.isExecutableFile(atPath: tool.path) {
            return String(localized: "\(tool.path) 없음. \(fix)")
        }
        let text = (try? await run(ffmpeg, ["-hide_banner", "-version"]).text) ?? ""
        guard let version = ffmpegVersion(text) else { return String(localized: "ffmpeg 버전 확인 불가") }
        // HDR 메타데이터 자동 전달(7.0), loopback decoder(7.0), VT 소수 품질값(8.1) 등이 버전에 묶여 있다.
        guard version >= (8, 1) else { return String(localized: "ffmpeg \(version.0).\(version.1): 8.1 이상 필요. \(fix)") }
        let missing = missingLibraries(text)
        return missing.isEmpty ? nil : String(localized: "\(ffmpeg.path)에 \(missing.joined(separator: "·")) 없음. \(fix)")
    }
}

/// 버전이 어긋나지 않게 ffmpeg와 ffprobe가 함께 있는 첫 폴더: Homebrew(Apple Silicon) → MacPorts → /usr/local(수동 설치).
/// 없으면 Homebrew 폴더라 `problem()`이 그 경로로 설치를 안내한다. 버전은 보지 않고 먼저 찾은 것을 쓴다.
private let binDir: URL = {
    let dirs = ["/opt/homebrew/bin", "/opt/local/bin", "/usr/local/bin"].map { URL(filePath: $0) }
    return dirs.first { dir in
        ["ffmpeg", "ffprobe"].allSatisfy { FileManager.default.isExecutableFile(atPath: dir.appending(path: $0).path) }
    } ?? dirs[0]
}()

/// 품질 탐색(libvmaf)과 고압축 모드(libsvtav1)에 필요하지만 `ffmpeg -version`의 빌드 구성에 없는 라이브러리.
/// Homebrew가 아닌 ffmpeg는 빠져 있을 수 있어, 파일마다 탐색이 실패하기 전에 시작 화면에서 알린다.
func missingLibraries(_ versionText: String) -> [String] {
    ["libvmaf", "libsvtav1"].filter { !versionText.contains("--enable-\($0)") }
}

func ffmpegVersion(_ text: String) -> (Int, Int)? {
    guard let match = text.firstMatch(of: /ffmpeg version n?(\d+)\.(\d+)/),
          let major = Int(match.1), let minor = Int(match.2) else { return nil }
    return (major, minor)
}
