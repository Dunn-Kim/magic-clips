// 목록 한 줄: 파일 이름, 단계·결과, 진행률과 속도계.

import MagicClipCore
import SwiftUI

struct ItemRow: View {
    let item: Queue.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Spacer()
                // 툴팁 대신 두 줄까지 보여 줘서 긴 실패 메시지도 읽을 수 있게 한다.
                Text(status)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 360, alignment: .trailing)
            }

            if let stage = item.stage {
                HStack(spacing: 10) {
                    if case .encoding(let progress) = stage {
                        ProgressView(value: progress.fraction)
                        SpeedMeter(progress: progress)
                    } else {
                        ProgressView().progressViewStyle(.linear)  // 끝을 알 수 없는 단계
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var status: String {
        switch item.stage {
        case .analyzing: String(localized: "분석 중")
        case .searching: String(localized: "품질 탐색 중")
        case .encoding(let progress): String(localized: "인코딩 \(Int(progress.fraction * 100))%")
        case .verifying: String(localized: "검증 중")
        case nil: item.summary ?? String(localized: "대기")
        }
    }
}

/// 인코딩 속도계: 초당 프레임 수, 실시간 대비 배속, 남은 시간.
private struct SpeedMeter: View {
    let progress: EncodeProgress

    var body: some View {
        Label {
            Text([
                progress.fps.map { "\(Int($0.rounded())) fps" },
                progress.speed.map { String(format: "%.1f×", $0) },
                progress.eta.map { String(localized: "약 \(remaining($0)) 남음") },
            ].compactMap { $0 }.joined(separator: " · "))
                .monospacedDigit()
        } icon: {
            Image(systemName: "gauge.with.dots.needle.67percent")
        }
        .foregroundStyle(.secondary)
        .fixedSize()
    }

    /// 1시간 미만은 "4:05", 이상은 "1:04:05".
    private func remaining(_ seconds: Double) -> String {
        let duration = Duration.seconds(seconds.rounded())
        return duration.formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}
