// 최종 인코딩 실행과 ffmpeg -progress 진행률 해석.

import Foundation

extension Tools {
    /// `-progress` 블록(약 0.5초마다)이 끝날 때마다 진행률·속도를 `progress`에 넘긴다.
    func encode(_ args: [String], duration: Double, progress: @escaping (EncodeProgress) -> Void) async throws {
        let global = ["-nostdin", "-y", "-hide_banner", "-v", "error", "-progress", "pipe:1", "-nostats"]
        var current = EncodeProgress()
        try await run(ffmpeg, global + args) { line in
            if current.apply(line, duration: duration) { progress(current) }
        }
    }
}

extension EncodeProgress {
    /// ffmpeg `-progress` 출력 한 줄(key=value)을 반영한다. 블록 끝(`progress=`)이면 true.
    mutating func apply(_ line: String, duration: Double) -> Bool {
        let parts = line.split(separator: "=", maxSplits: 1)
        guard parts.count == 2 else { return false }
        let value = parts[1].trimmingCharacters(in: .whitespaces)
        switch parts[0] {
        case "out_time_us":
            if duration > 0, let us = Double(value) { fraction = min(max(us / 1_000_000 / duration, 0), 1) }
        case "fps":
            fps = Double(value)
        case "speed":
            speed = Double(value.dropLast())  // "2.35x". 아직 모르면 "N/A" → nil
        case "progress":
            // 남은 재생 길이 ÷ 배속
            if duration > 0, let speed, speed > 0 { eta = duration * (1 - fraction) / speed }
            return true
        default:
            break
        }
        return false
    }
}
