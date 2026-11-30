// 품질 탐색 판정(ab-av1 crf-search 규칙): 다음에 시험할 품질값과 결론. 순수 함수.

import Foundation

/// 목표 VMAF를 만족하는 가장 압축된 품질값을 찾는다.
/// 판정 규칙(샘플 위치, 보간 이분 탐색, 샘플 평균 VMAF, 크기 비율)은 ab-av1 0.12 crf-search와 같다.
/// 다른 점: 품질값마다 ffmpeg 한 번으로 인코딩과 VMAF를 동시에 돌리고(loopback decoder) 원본은 VideoToolbox로 디코드한다.
/// ab-av1처럼 인코딩 → VMAF를 순서대로 돌리면 하드웨어 인코딩 동안 CPU가 놀고 VMAF 동안 포화돼 부하가 파동치고 느리다
/// (1080p60 20초 샘플 실측: 18.7s → 10.8s, 점수·크기 동일).

extension Mode {
    /// 탐색 범위(ab-av1 기본값). 내부 q는 클수록 저화질이 되도록 VT 품질값(클수록 고화질)의 부호를 뒤집는다.
    var qRange: ClosedRange<Int> { self == .fast ? -100 ... -10 : 5...70 }
    func quality(q: Int) -> Int { self == .fast ? -q : q }
}

struct Attempt: Equatable {
    /// 클수록 저화질.
    var q: Int
    /// 샘플 VMAF 평균.
    var score: Float
    /// 인코딩한 샘플 바이트 합 ÷ 원본 샘플 바이트 합 × 100.
    var percent: Double
}

enum SearchResult: Equatable {
    case found(quality: Double, videoPercent: Double)
    case noSuitable
}

enum SearchStep: Equatable {
    case next(Int)
    case done(Attempt)
    case noSuitable
}

/// 지금까지의 시도로 다음에 시험할 q 또는 결론을 정한다. ab-av1 crf_search.rs의 run 루프를 그대로 옮겼다
/// (crf 간격 1, 기본 범위라 2회째에 20/80% 지점으로 좁힌다).
func nextStep(after attempts: [Attempt], minScore: Float, maxPercent: Double, qRange: ClosedRange<Int>) -> SearchStep {
    let (minQ, maxQ) = (qRange.lowerBound, qRange.upperBound)
    guard let last = attempts.last else { return .next((minQ + maxQ) / 2) }
    let run = attempts.count
    // 목표에 이만큼 가까우면 받아들인다. 회차마다 0.1, 0.2, 0.4 …로 늘어난다.
    let tolerance = max(pow(2, Float(run - 1)) * 0.1, 0.1)
    let smallEnough = last.percent <= maxPercent
    if last.score > minScore {
        if smallEnough && last.score < minScore + tolerance { return .done(last) }
        if let upper = attempts.filter({ $0.q > last.q }).min(by: { $0.q < $1.q }) {
            if upper.q == last.q + 1 { return smallEnough ? .done(last) : .noSuitable }
            return .next(lerp(minScore, worse: upper, better: last))
        }
        if last.q == maxQ { return smallEnough ? .done(last) : .noSuitable }
        if run == 1 && last.q + 1 < maxQ { return .next(Int((Float(last.q) * 0.4 + Float(maxQ) * 0.6).rounded())) }
        return .next(maxQ)
    }
    if !smallEnough || last.q == minQ { return .noSuitable }
    if let lower = attempts.filter({ $0.q < last.q }).max(by: { $0.q < $1.q }) {
        if lower.q + 1 == last.q { return lower.percent <= maxPercent ? .done(lower) : .noSuitable }
        return .next(lerp(minScore, worse: last, better: lower))
    }
    if run == 1 && last.q > minQ + 1 { return .next(Int((Float(last.q) * 0.4 + Float(minQ) * 0.6).rounded())) }
    return .next(minQ)
}

/// 두 시도의 VMAF를 직선으로 이어 목표 점수가 나올 q를 추정한다. 두 q 사이로 자른다.
private func lerp(_ minScore: Float, worse: Attempt, better: Attempt) -> Int {
    let factor = (minScore - worse.score) / (better.score - worse.score)
    let q = Int((Float(worse.q) - Float(worse.q - better.q) * factor).rounded())
    return min(max(q, better.q + 1), worse.q - 1)
}
