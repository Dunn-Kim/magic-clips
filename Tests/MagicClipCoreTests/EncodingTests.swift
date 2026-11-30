import Foundation
import Testing
@testable import MagicClipCore

@Test func encodeArgsKeepCoverArtAndSkipNeedlessFlags() {
    let part = URL(filePath: "/v/o.part")
    let job = Job(videoIndex: 0, container: .mp4, output: part, gop: 300, dataStreams: 0)
    let fast = encodeArgs(input: mp4, output: part, job: job, mode: .fast, quality: 62, threads: nil)
    #expect(fast.contains("-c:V") && !fast.contains("-c:v"))
    #expect(fast.contains("hvc1") && fast.contains("-dn"))
    #expect(!fast.contains("+faststart") && !fast.contains("-map_metadata"))
    #expect(!fast.contains("-movflags"), "MP4에 use_metadata_tags를 쓰면 커버 아트가 사라진다")
    let movArgs = encodeArgs(input: mov, output: part, job: Job(videoIndex: 0, container: .mp4, output: part, gop: 300, dataStreams: 1), mode: .max, quality: 30, threads: nil)
    #expect(movArgs.contains("+use_metadata_tags"))
    let svt = encodeArgs(input: mkv, output: part, job: Job(videoIndex: 0, container: .mkv, output: part, gop: 240, dataStreams: 0), mode: .max, quality: 31, threads: nil)
    #expect(svt.contains("scd=1:crf=31:tune=0:enable-variance-boost=1:enable-qm=1:qm-min=0"))
    #expect(!svt.contains("hvc1") && !svt.contains("-movflags"))
}

@Test func cpuLimitBecomesThreadsPerFile() {
    // 설정이 없거나 상한(70%)을 넘으면 70%: 11코어 → 7.
    #expect(threadBudget(limitPercent: 0, workers: 1, cores: 11) == 7)
    #expect(threadBudget(limitPercent: 100, workers: 1, cores: 11) == 7)
    #expect(threadBudget(limitPercent: 0, workers: 2, cores: 11) == 3)
    #expect(threadBudget(limitPercent: 50, workers: 1, cores: 11) == 5)
    #expect(threadBudget(limitPercent: 50, workers: 2, cores: 11) == 2)
    #expect(threadBudget(limitPercent: 25, workers: 2, cores: 4) == 1)
    let svt = encodeArgs(input: mkv, output: URL(filePath: "/v/o.part"), job: Job(videoIndex: 0, container: .mkv, output: mkv, gop: 240, dataStreams: 0), mode: .max, quality: 31, threads: 4)
    #expect(svt.starts(with: ["-threads", "4", "-i"]) && svt.contains("-filter_threads"))
    #expect(svt.contains("scd=1:crf=31:tune=0:enable-variance-boost=1:enable-qm=1:qm-min=0:lp=4"))
}

@Test func governorShrinksOrGrowsWorkTowardLimit() {
    #expect(nextWork(1, limit: 0.7, usage: 1) == 0.7)        // 다 쓰면 70%만 돌린다
    #expect(nextWork(0.7, limit: 0.7, usage: 0.35) == 1)     // 밑돌면 늘린다(최대 1)
    #expect(nextWork(1, limit: 0.7, usage: 20) == 0.05)      // 최소 5%
    #expect(nextWork(0.3, limit: 0.7, usage: 0) == 1)        // 쉬는 중이면 막지 않는다
    #expect(cpuLimitPercent(0) == 70 && cpuLimitPercent(50) == 50 && cpuLimitPercent(100) == 70)
}
