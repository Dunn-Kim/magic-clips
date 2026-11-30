// 탐색용 샘플 위치와 잘라 내기 인자.

import Foundation

struct SampleSpan: Equatable {
    var start: Double
    /// nil이면 비디오 전체(full pass).
    var frames: Int?
}

/// 12분마다 20초 샘플을 고르게 놓는다. 샘플 합이 길이의 85% 이상이면 전체를 한 번에 쓴다.
/// ab-av1과 달리 full pass도 비디오만 잘라 크기 비율의 분모를 비디오 바이트로 맞춘다(파이프라인 크기 예측과 같은 기준).
func sampleSpans(duration: Double, fps: Double) -> [SampleSpan] {
    let count = max(1, Int((duration / 720).rounded(.up)))
    if 20 * Double(count) >= duration * 0.85 { return [SampleSpan(start: 0, frames: nil)] }
    let gap = (duration - 20 * Double(count)) / Double(count + 1)
    let frames = max(1, Int((20 * fps).rounded()))
    return (0..<count).map { SampleSpan(start: (gap * Double($0 + 1) + 20 * Double($0)).rounded(.down), frames: frames) }
}

/// 원본에서 비디오 샘플만 copy로 잘라 낸다. `genpts`는 타임스탬프 없는 패킷이 있는 입력(일부 AVI·TS)을 위한 재시도용.
func cutArgs(input: URL, videoIndex: Int, span: SampleSpan, output: URL, genpts: Bool) -> [String] {
    var args = ["-nostdin", "-v", "error", "-y"]
    if genpts { args += ["-fflags", "+genpts"] }
    if span.frames != nil { args += ["-ss", String(format: "%g", span.start)] }
    args += ["-i", input.path, "-map", "0:\(videoIndex)"]
    if let frames = span.frames { args += ["-frames:v", "\(frames)"] }
    return args + ["-c:v", "copy", "-an", "-sn", "-dn", "-f", "matroska", output.path]
}
