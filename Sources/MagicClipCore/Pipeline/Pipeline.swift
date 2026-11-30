// 파일 하나의 처리 순서(분석 → 탐색 → 인코딩 → 검증 → 이름 변경). 판단은 각 폴더에 맡긴다.

import Foundation

/// 파일 하나를 분석 → 품질 탐색 → 인코딩 → 검증 → 이름 변경 순서로 처리한다. 원본은 건드리지 않는다.
/// 단계 순서만 다루고, 판단은 Routing·Verification에, 도구 호출은 Tools에 맡긴다.
public func compress(
    _ input: URL, mode: Mode, tools: Tools, status: @escaping @Sendable (Stage) -> Void
) async -> Outcome {
    let fm = FileManager.default
    let temp = fm.temporaryDirectory.appending(path: "magic-clip-\(UUID().uuidString)")
    var part: URL?
    // 실패·취소 시 수십 GB짜리 임시 파일을 남기지 않는다.
    defer {
        try? fm.removeItem(at: temp)
        if let part { try? fm.removeItem(at: part) }
    }
    do {
        status(.analyzing)
        let probe = try await tools.probe(input)
        let job: Job
        switch decide(probe, input: input, mode: mode) {
        case .skip(let reason): return .skipped(reason)
        case .encode(let decided): job = decided
        }
        if fm.fileExists(atPath: job.output.path) { return .skipped(String(localized: "출력 파일이 이미 있음")) }
        let fileSize = try size(of: input)
        let free = try input.deletingLastPathComponent()
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage ?? 0
        // 결과가 원본의 85%를 넘으면 어차피 버리므로 그만큼만 있으면 된다.
        if Double(free) < Double(fileSize) * maxSizeRatio { return .failed(String(localized: "디스크 공간 부족")) }
        // 원본 전체를 읽는 패킷 집계는 품질 탐색과 겹쳐 돌린다. 먼저 반환하면 자동으로 취소된다.
        async let packets = tools.videoPackets(input, stream: job.videoIndex)

        status(.searching)
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)
        let quality: Double, videoPercent: Double
        switch try await tools.search(input, probe: probe, job: job, mode: mode, tempDir: temp) {
        case .found(let q, let percent): (quality, videoPercent) = (q, percent)
        case .noSuitable: return .skipped(String(localized: "목표 화질을 \(Int(maxSizeRatio * 100))% 이하 크기로 낼 수 없음"))
        }
        let video = try await packets
        let predicted = predictedFileSize(fileSize: fileSize, videoBytes: video.bytes, videoPercent: videoPercent)
        guard passesSizeGate(predicted, original: fileSize) else {
            return .skipped(String(localized: "예상 크기 \(percent(predicted, of: fileSize))%: 절감 부족"))
        }

        // 이름이 같은 두 입력(a.mkv, a.avi)이 동시에 돌아도 서로의 임시 파일을 덮어쓰지 않게 실행마다 다른 이름을 쓴다.
        let partURL = job.output.appendingPathExtension("\(UUID().uuidString).part")
        part = partURL
        status(.encoding(EncodeProgress()))
        try await tools.encode(encodeArgs(input: input, output: partURL, job: job, mode: mode, quality: quality, threads: tools.threads),
                               duration: probe.duration ?? 0) { status(.encoding($0)) }

        status(.verifying)
        let result = try await tools.probe(partURL)
        // 전체 디코드와 패킷 집계는 서로 독립이라 함께 돌린다.
        async let decodes: Void = tools.checkDecodes(partURL)
        let resultPackets = try await tools.videoPackets(partURL, stream: result.videoStreams.first?.index ?? 0)
        try await decodes
        if let problem = verify(original: probe, originalVideoPackets: video.count, output: result, outputVideoPackets: resultPackets.count) {
            return .failed(String(localized: "검증 실패: \(problem)"))
        }
        let after = try size(of: partURL)
        guard passesSizeGate(after, original: fileSize) else {
            return .skipped(String(localized: "결과 크기 \(percent(after, of: fileSize))%: 절감 부족"))
        }

        try fm.moveItem(at: partURL, to: job.output)
        part = nil
        let attributes = try fm.attributesOfItem(atPath: input.path)
        try fm.setAttributes(
            [.creationDate: attributes[.creationDate], .modificationDate: attributes[.modificationDate]].compactMapValues { $0 },
            ofItemAtPath: job.output.path
        )
        return .done(before: fileSize, after: after, note: job.dataStreams > 0 ? String(localized: "데이터 스트림 \(job.dataStreams)개 제외") : nil)
    } catch {
        return .failed(Task.isCancelled ? String(localized: "취소됨") : error.localizedDescription)
    }
}

func size(of url: URL) throws -> Int64 {
    Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
}

private func percent(_ part: Int64, of whole: Int64) -> Int {
    Int((Double(part) / Double(whole) * 100).rounded())
}
