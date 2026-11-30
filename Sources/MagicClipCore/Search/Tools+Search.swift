// 품질 탐색 실행: 샘플을 잘라 두고 품질값마다 인코딩하며 VMAF를 잰다.

import Foundation

extension Tools {
    /// 샘플을 잘라 두고, 품질값마다 샘플을 인코딩하며 VMAF를 잰다. 판정은 Search.swift의 `nextStep`이 한다.
    func search(_ input: URL, probe: Probe, job: Job, mode: Mode, tempDir: URL) async throws -> SearchResult {
        guard let video = probe.videoStreams.first, let width = video.width, let height = video.height else {
            throw ToolError(errorDescription: String(localized: "품질 탐색 실패: \(String(localized: "비디오 스트림 없음"))"))
        }
        let fps = frameRate(video.avgFrameRate) ?? frameRate(video.rFrameRate) ?? 0
        var samples: [URL] = []
        for (i, span) in sampleSpans(duration: probe.duration ?? 0, fps: fps).enumerated() {
            let url = tempDir.appending(path: "sample\(i).mkv")
            let first = try await run(ffmpeg, cutArgs(input: input, videoIndex: job.videoIndex, span: span, output: url, genpts: false), check: false)
            if first.status != 0 {
                try await run(ffmpeg, cutArgs(input: input, videoIndex: job.videoIndex, span: span, output: url, genpts: true))
            }
            samples.append(url)
        }
        let sampleBytes = try samples.reduce(Int64(0)) { $0 + (try size(of: $1)) }
        let filter = vmafFilter(width: width, height: height, fps: fps, pixFmt: video.pixFmt,
                                threads: threads ?? ProcessInfo.processInfo.activeProcessorCount)
        var attempts: [Attempt] = []
        while true {
            switch nextStep(after: attempts, minScore: minVMAF, maxPercent: maxSizeRatio * 100, qRange: mode.qRange) {
            case .next(let q):
                var scores: [Float] = [], encodedBytes: Int64 = 0
                for (i, sample) in samples.enumerated() {
                    let encoded = tempDir.appending(path: "encoded\(i).mkv")
                    let result = try await run(ffmpeg, measureArgs(sample: sample, encoded: encoded, mode: mode,
                                                                   quality: mode.quality(q: q), gop: job.gop, filter: filter, threads: threads))
                    guard let score = vmafScore(result.err) else {
                        throw ToolError(errorDescription: String(localized: "품질 탐색 실패: \(result.lastErrorLine)"))
                    }
                    scores.append(score)
                    encodedBytes += try size(of: encoded)
                }
                attempts.append(Attempt(q: q, score: scores.reduce(0, +) / Float(scores.count),
                                        percent: Double(encodedBytes) * 100 / Double(sampleBytes)))
            case .done(let best):
                return .found(quality: Double(mode.quality(q: best.q)), videoPercent: best.percent)
            case .noSuitable:
                return .noSuitable
            }
        }
    }
}
