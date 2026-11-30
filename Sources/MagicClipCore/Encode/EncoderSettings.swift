// 인코더 설정과 최종 인코딩 인자. 품질 탐색 샘플과 최종 인코딩이 같은 설정을 쓴다.

import Foundation

public enum Mode: Sendable {
    /// VideoToolbox HEVC 하드웨어 인코딩.
    case fast
    /// SVT-AV1 소프트웨어 인코딩.
    case max
}

let svtPreset = "4"
let svtParams = ["tune=0", "enable-variance-boost=1", "enable-qm=1", "qm-min=0"]

/// 비디오 인코더 인자. 대문자 V: 커버 아트(attached pic)는 copy로 두고 실제 비디오에만 적용한다.
/// `threads`: CPU 사용 한도. SVT-AV1만 CPU로 인코딩하므로 lp(쓸 논리 코어 수)로 넘긴다. nil이면 모든 코어.
func videoArgs(mode: Mode, quality: Double, gop: Int, threads: Int?) -> [String] {
    let q = String(format: "%g", quality)
    let codec: [String] = switch mode {
    case .fast:
        ["-c:V", "hevc_videotoolbox", "-q:V", q, "-bf:V", "2", "-g:V", "\(gop)", "-profile:V", "main10", "-pix_fmt:V", "p010le"]
    case .max:
        ["-c:V", "libsvtav1", "-preset:V", svtPreset, "-crf:V", q, "-g:V", "\(gop)", "-pix_fmt:V", "yuv420p10le",
         "-svtav1-params:V", (["scd=1", "crf=\(q)"] + svtParams + (threads.map { ["lp=\($0)"] } ?? [])).joined(separator: ":")]
    }
    return codec + ["-fps_mode:V", "passthrough"]
}

/// 최종 인코딩의 입력·스트림 매핑·코덱·출력 인자. 프로세스 수준 옵션(-nostdin, -progress 등)은 `Tools.encode`가 붙인다.
func encodeArgs(input: URL, output: URL, job: Job, mode: Mode, quality: Double, threads: Int?) -> [String] {
    var args = decoderThreads(threads) + ["-i", input.path, "-map", "0", "-dn", "-c", "copy"]
        + videoArgs(mode: mode, quality: quality, gop: job.gop, threads: threads)
    if let threads { args += ["-filter_threads", "\(threads)"] }
    if mode == .fast && job.container != .mkv { args += ["-tag:V", "hvc1"] }
    args += ["-max_muxing_queue_size", "9999"]
    // MOV(iPhone)의 com.apple.quicktime.* 키(위치·촬영일)를 지킨다. MP4 입력에 쓰면 커버 아트가 사라져서(ffmpeg 9.1 실측) MOV 입력에만 붙인다.
    if input.pathExtension.lowercased() == "mov" { args += ["-movflags", "+use_metadata_tags"] }
    args += ["-f", job.container.muxer, output.path]
    return args
}
