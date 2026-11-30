// 품질 탐색 실행: 샘플을 잘라 두고 품질값마다 인코딩하며 VMAF를 잰다.

import Foundation

extension Tools {
    /// 샘플을 잘라 두고, 품질값마다 샘플을 인코딩하며 VMAF를 잰다. 판정은 Search.swift의 `nextStep`이 한다.
    func search(_ input: URL, probe: Probe, job: Job, mode: Mode, tempDir: URL) async throws -> SearchResult {
        // ffmpeg는 디코드할 때 회전을 적용하므로 VMAF 모델·업스케일은 화면상 크기로 고른다(ab-av1은 인코딩 결과 크기를 쓴다).
        // 저장된 크기(1280x720)로 고르면 세로 영상(720x1280)을 1920 폭으로 늘려 점수가 10점 틀어졌다(실측).
        guard let video = probe.videoStreams.first, let display = video.displaySize else {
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
        let filter = vmafFilter(width: display[0], height: display[1], fps: fps, pixFmt: video.pixFmt,
                                threads: threads ?? ProcessInfo.processInfo.activeProcessorCount)
        var attempts: [Attempt] = []
        while true {
            switch nextStep(after: attempts, minScore: minVMAF, maxPercent: maxSizeRatio * 100, qRange: mode.qRange) {
            case .next(let q):
                var scores: [Float] = [], encodedBytes: Int64 = 0
                for (i, sample) in samples.enumerated() {
                    let encoded = tempDir.appending(path: "encoded\(i).mkv")
                    let result = try await run(ffmpeg, measureArgs(sample: sample, encoded: encoded, mode: mode,
                                                                   quality: mode.quality(q: q), gop: job.gop, filter: filter, threads: threads,
                                                                   hwDecode: video.hardwareDecodeMatchesSoftware))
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
