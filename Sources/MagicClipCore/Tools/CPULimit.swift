// CPU 사용 한도: 설정(%)을 파일당 스레드 수로, ffmpeg 디코더 스레드 인자.

import Foundation

/// CPU 사용 한도의 최댓값이자 기본값(%). 탐색·SVT-AV1이 모든 코어를 계속 채우면 Mac 전체가 버벅여서 상한을 둔다.
public let maxCPULimit = 70

/// 설정의 CPU 사용 한도(%)를 파일 하나가 쓸 스레드 수로 바꾼다. 동시에 처리하는 파일 수로 나눈다.
/// 설정이 없거나(0) 상한을 넘으면 상한을 쓴다.
public func threadBudget(limitPercent: Int, workers: Int, cores: Int = ProcessInfo.processInfo.activeProcessorCount) -> Int {
    let percent = (1...maxCPULimit).contains(limitPercent) ? limitPercent : maxCPULimit
    return max(1, cores * percent / 100 / max(1, workers))
}

/// 디코더 스레드(입력 옵션이라 -i 앞에 둔다). 한도가 없으면 ffmpeg 기본값(코어 수)을 쓴다.
func decoderThreads(_ threads: Int?) -> [String] {
    threads.map { ["-threads", "\($0)"] } ?? []
}
