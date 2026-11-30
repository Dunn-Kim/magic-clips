// CPU 사용 한도를 실제로 지킨다: 자식 프로세스의 CPU 시간을 재서 넘으면 잠깐 멈춘다(cpulimit 방식).

import Darwin
import Foundation

/// 스레드 수 제한만으로는 디코더·필터·VMAF가 각자 스레드를 써서 합이 한도를 넘는다(실측).
/// 0.1초마다 실행 중인 자식 전체의 CPU 시간을 재고, 한도를 넘은 만큼 그 주기의 일부 동안 SIGSTOP으로 멈췄다가 SIGCONT로 되살린다.
/// 앱 전체에 하나라서 동시에 처리하는 파일들이 한도를 나눠 쓴다.
/// ponytail: 멈춘 사이에 앱이 죽으면 자식이 멈춘 채 남는다(한 번에 0.1초 이하라 드묾). 문제 되면 시작할 때 남은 magic-clip 자식을 정리한다.
public actor CPUGovernor {
    public static let shared = CPUGovernor()

    private let period = 0.1
    /// 평균으로 맞추는 방식이라 1초 단위로 재면 1–3%p 넘쳤다(실측, 70% 한도에서 최대 73%). 목표를 한도보다 조금 낮춘다.
    private let margin = 0.95
    private let cores = Double(ProcessInfo.processInfo.activeProcessorCount)
    /// 전체 코어 대비 비율(0.7 = 70%). 앱이 한도를 정하기 전(nil)에는 아무것도 하지 않는다.
    private var limit: Double?
    private var pids: Set<pid_t> = []
    private var running = false

    /// 설정의 CPU 사용 한도(%). 범위를 벗어나면 상한(maxCPULimit)을 쓴다.
    public func setLimit(percent: Int) { limit = Double(cpuLimitPercent(percent)) / 100 }

    func add(_ pid: pid_t) {
        guard limit != nil else { return }
        pids.insert(pid)
        if !running {
            running = true
            Task { await loop() }
        }
    }

    func remove(_ pid: pid_t) { pids.remove(pid) }

    private func loop() async {
        // 처음부터 한도 비율로 돌려, 사용률을 재기 전 첫 주기에 한도를 넘지 않게 한다.
        var work = (limit ?? 1) * margin
        while !pids.isEmpty, let limit {
            let start = ContinuousClock.now
            let before = pids.reduce(into: [pid_t: Double]()) { $0[$1] = cpuSeconds($1) }
            try? await Task.sleep(for: .seconds(period * work))
            if work < 1 {
                let stopped = pids
                stopped.forEach { kill($0, SIGSTOP) }
                try? await Task.sleep(for: .seconds(period * (1 - work)))
                stopped.forEach { kill($0, SIGCONT) }
            }
            let elapsed = (ContinuousClock.now - start) / .seconds(1)
            // 주기 중에 끝난 프로세스는 마지막 값을 알 수 없어 빼고 센다.
            let used = before.reduce(0.0) { sum, entry in sum + max(0, (cpuSeconds(entry.key) ?? entry.value) - entry.value) }
            work = nextWork(work, limit: limit * margin, usage: used / (elapsed * cores))
        }
        running = false
    }
}

/// 다음 주기에 돌릴 비율. 지난 주기 사용률이 한도를 넘었으면 그만큼 줄이고, 밑돌면 늘린다(최소 5%).
func nextWork(_ work: Double, limit: Double, usage: Double) -> Double {
    guard usage > 0.001 else { return 1 }
    return min(1, max(0.05, work * limit / usage))
}

/// 프로세스가 지금까지 쓴 CPU 시간(초, 사용자+시스템). 이미 끝났으면 nil.
private func cpuSeconds(_ pid: pid_t) -> Double? {
    var info = rusage_info_v2()
    let status = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
    }
    guard status == 0 else { return nil }
    // Apple Silicon에서 값의 단위는 나노초가 아니라 mach 틱이다.
    return Double(info.ri_user_time + info.ri_system_time) * timebase / 1e9
}

private let timebase: Double = {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    return Double(info.numer) / Double(info.denom)
}()
