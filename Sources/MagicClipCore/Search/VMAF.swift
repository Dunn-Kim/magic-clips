// VMAF 측정: 목표 점수, libvmaf 그래프, 인코딩과 측정을 한 번에 하는 ffmpeg 인자, 점수 해석.

import Foundation

/// 샘플 평균 VMAF가 전체 파일보다 1.5–2.7점 높게 나온다는 보고가 있어 목표 95에 1점 마진을 둔다.
let minVMAF: Float = 96

/// libvmaf 그래프. 모델·업스케일·픽셀 형식 규칙은 ab-av1 args/vmaf.rs와 같다. dis = 인코딩 결과(loopback), ref = 샘플 원본.
func vmafFilter(width: Int, height: Int, fps: Double, pixFmt: String?, threads: Int) -> String {
    let uhd = width > 2560 && height > 1440
    let model = "vmaf_v1.0.16_" + (fps >= 50 ? "hfr_" : "") + (uhd ? "1d5h_2160" : "3d0h")
    // 모델 해상도의 90% 미만이면 bicubic으로 키운다. 비율이 더 모자란 축을 맞춘다.
    let (tw, th) = uhd ? (3840, 2160) : (1920, 1080)
    var scale = ""
    if width * 10 < tw * 9 && height * 10 < th * 9 {
        scale = Double(height) / Double(th) > Double(width) / Double(tw) ? "scale=-1:\(th):flags=bicubic," : "scale=\(tw):-1:flags=bicubic,"
    }
    let format = ["yuv422p10le", "yuv444p10le"].contains(pixFmt ?? "") ? pixFmt! : "yuv420p10le"
    let prep = "format=\(format),\(scale)setpts=PTS-STARTPTS,settb=AVTB"
    return "[dec:0]\(prep)[dis];[0:v]\(prep)[ref];[dis][ref]libvmaf=shortest=true:ts_sync_mode=nearest:n_subsample=4:n_threads=\(threads):model=version=\(model)[vmaf]"
}

/// 샘플 하나를 최종 인코딩과 같은 설정으로 인코딩하면서 그 결과를 곧바로 디코드해 VMAF를 낸다.
/// 점수는 stderr의 "VMAF score:" 줄(info 로그)로 나온다.
/// `hwDecode`: 원본을 VideoToolbox로 디코드해 CPU를 아낀다. 결과가 소프트웨어 디코드와 같은 입력에서만 켠다.
func measureArgs(sample: URL, encoded: URL, mode: Mode, quality: Int, gop: Int, filter: String, threads: Int?, hwDecode: Bool) -> [String] {
    ["-nostdin", "-hide_banner", "-nostats", "-v", "info", "-y"]
        + (threads.map { ["-filter_complex_threads", "\($0)"] } ?? [])
        + decoderThreads(threads) + (hwDecode ? ["-hwaccel", "videotoolbox"] : []) + ["-i", sample.path, "-map", "0:v:0"]
        + videoArgs(mode: mode, quality: Double(quality), gop: gop, threads: threads)
        + ["-an", "-f", "matroska", encoded.path]
        + decoderThreads(threads) + ["-dec", "0:0", "-filter_complex", filter, "-map", "[vmaf]", "-f", "null", "-"]
}

func vmafScore(_ stderr: String) -> Float? {
    guard let line = stderr.split(separator: "\n").last(where: { $0.contains("VMAF score: ") }),
          let range = line.range(of: "VMAF score: ") else { return nil }
    return Float(line[range.upperBound...].trimmingCharacters(in: .whitespaces))
}
