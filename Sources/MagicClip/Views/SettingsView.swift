// 설정 창: 언어, CPU 사용 한도.

import MagicClipCore
import SwiftUI

/// 앱별 언어. 시스템 설정 → 언어 및 지역 → 앱별 언어와 같은 값(앱 도메인의 AppleLanguages)을 쓴다.
/// UI와 MagicClipCore의 메시지가 모두 같은 번들 지역화를 따르도록 다시 열 때 적용한다.
struct SettingsView: View {
    @State private var language = (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String])?
        .first.map { String($0.prefix(2)) } ?? ""
    @State private var changed = false
    @AppStorage(cpuLimitKey) private var cpuLimit = maxCPULimit
    private let cores = ProcessInfo.processInfo.activeProcessorCount

    var body: some View {
        Form {
            Picker("언어", selection: $language) {
                Text("시스템 설정").tag("")
                Text(verbatim: "한국어").tag("ko")
                Text(verbatim: "English").tag("en")
            }
            if changed {
                Text("앱을 종료했다가 다시 열면 적용됩니다").foregroundStyle(.secondary)
            }
            // 인코딩·VMAF·디코드 스레드 수로 제한한다(MagicClipCore threadBudget). 하드웨어 인코딩(빠름)은 CPU를 거의 쓰지 않는다.
            Picker("CPU 사용 한도", selection: $cpuLimit) {
                ForEach([maxCPULimit, 50, 25], id: \.self) { percent in
                    Text("\(percent)% (코어 \(max(1, cores * percent / 100))개)").tag(percent)
                }
            }
            Text("처리 중인 파일에는 다음 파일부터 적용됩니다").font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: language) { _, new in
            if new.isEmpty {
                UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            } else {
                UserDefaults.standard.set([new], forKey: "AppleLanguages")
            }
            changed = true
        }
        .padding()
        .frame(width: 420)
    }
}
