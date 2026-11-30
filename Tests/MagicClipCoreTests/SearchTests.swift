import Foundation
import Testing
@testable import MagicClipCore

/// 시도를 하나씩 넣으며 `nextStep`이 고르는 다음 q를 모은다.
private func steps(_ results: [(score: Float, percent: Double)], mode: Mode) -> [SearchStep] {
    var attempts: [Attempt] = []
    var out = [nextStep(after: attempts, minScore: 96, maxPercent: 85, qRange: mode.qRange)]
    for r in results {
        guard case .next(let q) = out.last else { break }
        attempts.append(Attempt(q: q, score: r.score, percent: r.percent))
        out.append(nextStep(after: attempts, minScore: 96, maxPercent: 85, qRange: mode.qRange))
    }
    return out
}

/// ab-av1 0.12 crf-search가 1080p60 HEVC 파일에서 실제로 시험한 순서(VT 품질 55 → 82 → 66 → 62 → 61, 결과 없음)와 같아야 한다.
@Test func searchFollowsAbAv1OnRecordedRun() {
    let recorded: [(Float, Double)] = [(93.45282745361328, 79.49917491370469), (99.9163818359375, 565.4376050565646),
                                       (97.20906829833984, 195.0042391814314), (96.11705780029297, 149.08583451856128),
                                       (94.78678131103516, 110.00285422584075)]
    #expect(steps(recorded, mode: .fast) == [.next(-55), .next(-82), .next(-66), .next(-62), .next(-61), .noSuitable])
}

/// SVT-AV1: 중간(37)에서 시작해 80% 지점(57)으로 좁히고, 보간한 47이 허용 오차(3회째 0.4) 안이면 받아들인다.
@Test func searchInterpolatesAndAcceptsWithinTolerance() {
    let result = steps([(97, 40), (95, 20), (96.05, 30)], mode: .max)
    #expect(result == [.next(37), .next(57), .next(47), .done(Attempt(q: 47, score: 96.05, percent: 30))])
    #expect(Mode.max.quality(q: 47) == 47 && Mode.fast.quality(q: -55) == 55)
}

/// 목표 화질에 못 미치는데 이미 크면, 더 고화질은 더 크므로 바로 포기한다.
@Test func searchGivesUpWhenTooBigBelowTarget() {
    #expect(steps([(95, 90)], mode: .max) == [.next(37), .noSuitable])
}

@Test func samplesMatchAbAv1Positions() {
    // 155초 59.81fps: 가운데 하나, ab-av1 파일 이름 sample67+1196f와 같다.
    #expect(sampleSpans(duration: 155, fps: 59.81) == [SampleSpan(start: 67, frames: 1196)])
    // 13.6분: 12분마다 하나라 둘을 고르게 놓는다.
    #expect(sampleSpans(duration: 816, fps: 30) == [SampleSpan(start: 258, frames: 600), SampleSpan(start: 537, frames: 600)])
    // 샘플이 길이의 85% 이상이면 전체 한 번.
    #expect(sampleSpans(duration: 23, fps: 30) == [SampleSpan(start: 0, frames: nil)])
}

@Test func vmafModelAndScaleFollowAbAv1() {
    let hfr = vmafFilter(width: 1920, height: 1080, fps: 59.81, pixFmt: "yuv420p", threads: 11)
    #expect(hfr.hasSuffix("libvmaf=shortest=true:ts_sync_mode=nearest:n_subsample=4:n_threads=11:model=version=vmaf_v1.0.16_hfr_3d0h[vmaf]"))
    #expect(!hfr.contains("scale=") && hfr.hasPrefix("[dec:0]format=yuv420p10le,setpts=PTS-STARTPTS,settb=AVTB[dis];[0:v]"))
    #expect(vmafFilter(width: 1280, height: 720, fps: 30, pixFmt: nil, threads: 1).contains("scale=1920:-1:flags=bicubic,setpts"))
    #expect(vmafFilter(width: 960, height: 640, fps: 30, pixFmt: nil, threads: 1).contains("scale=-1:1080:flags=bicubic,"))
    #expect(vmafFilter(width: 1440, height: 1440, fps: 30, pixFmt: nil, threads: 1).hasSuffix("model=version=vmaf_v1.0.16_3d0h[vmaf]"))
    #expect(vmafFilter(width: 3840, height: 2160, fps: 30, pixFmt: "yuv422p10le", threads: 1).contains("format=yuv422p10le,setpts"))
    #expect(vmafFilter(width: 3840, height: 2160, fps: 60, pixFmt: nil, threads: 1).hasSuffix("vmaf_v1.0.16_hfr_1d5h_2160[vmaf]"))
}

@Test func parsesVMAFScoreLine() {
    let stderr = "[Parsed_libvmaf_6 @ 0x1] VMAF score: 96.662397\n[out#1/null @ 0x2] video:0KiB\n"
    #expect(vmafScore(stderr) == 96.662397)
    #expect(vmafScore("no score") == nil)
}

/// 세로 영상은 회전을 반영한 크기로 VMAF 모델·업스케일을 고르고, HW 디코드는 8비트 limited range에서만 쓴다.
@Test func vmafUsesDisplaySizeAndSafeHardwareDecode() throws {
    let rotated = try #require(try fixture("rotated_mp4").videoStreams.first)
    #expect(rotated.displaySize?[0] ?? 0 < rotated.displaySize?[1] ?? 0)
    #expect(rotated.hardwareDecodeMatchesSoftware)
    #expect(try fixture("hdr10_mkv").videoStreams.first?.hardwareDecodeMatchesSoftware == false)  // 10비트
    let sample = URL(filePath: "/t/s.mkv"), out = URL(filePath: "/t/e.mkv")
    #expect(measureArgs(sample: sample, encoded: out, mode: .fast, quality: 55, gop: 300, filter: "f", threads: nil, hwDecode: true).contains("-hwaccel"))
    #expect(!measureArgs(sample: sample, encoded: out, mode: .fast, quality: 55, gop: 300, filter: "f", threads: nil, hwDecode: false).contains("-hwaccel"))
}
