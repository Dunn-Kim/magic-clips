import AppKit
import SwiftUI

@main
struct MagicClipApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    // .app 번들 없이 `swift run`으로 띄워도 Dock 아이콘과 키보드 포커스를 갖도록 한다.
    init() { NSApplication.shared.setActivationPolicy(.regular) }

    var body: some Scene {
        Window("Magic Clip", id: "main") { ContentView(queue: delegate.queue) }
        // 창을 닫아도 앱과 작업은 메뉴 막대에 남는다. 종료는 ⌘Q나 이 메뉴의 "종료".
        MenuBarExtra("Magic Clip", systemImage: "film.stack") { MenuBarMenu(queue: delegate.queue) }
        Settings { SettingsView() }
    }
}

/// 대기열을 창과 따로 들고 있어서, 창을 닫았다 다시 열어도 작업과 목록이 이어진다.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let queue = Queue()

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// 열린 창이 하나도 남지 않으면 Dock에서 빠지고 메뉴 막대에만 남는다. "창 열기"가 되돌린다.
    /// SwiftUI `Window`는 닫아도 뷰를 유지해 onDisappear가 오지 않아서(실측) AppKit 알림을 쓴다.
    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { note in
            let closing = note.object as? NSWindow
            MainActor.assumeIsolated {
                let others = NSApp.windows.contains { $0 !== closing && ($0.isVisible || $0.isMiniaturized) && $0.styleMask.contains(.titled) }
                if !others { NSApp.setActivationPolicy(.accessory) }
            }
        }
    }

    /// 진행 중인 작업을 취소하고 임시·.part 파일 정리가 끝난 뒤에 종료한다.
    /// 바로 끝내면 정리 코드(defer)가 돌지 않아 수 GB짜리 .part 파일이 원본 옆에 남는다.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let running = queue.running else { return .terminateNow }
        running.cancel()
        Task {
            await running.value
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

private struct MenuBarMenu: View {
    let queue: Queue
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if !queue.items.isEmpty {
            Text("대기 \(queue.pendingCount) · 완료 \(queue.finishedCount)/\(queue.items.count)")
        }
        Button("창 열기") {
            NSApp.setActivationPolicy(.regular)
            openWindow(id: "main")
            // 메뉴 막대 메뉴에서 누르면 macOS 14+의 협조적 activate()가 거절돼 창이 뒤에 열린다(실측).
            DispatchQueue.main.async { NSApp.activate(ignoringOtherApps: true) }
        }
        Divider()
        Button("종료") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

/// 앱별 언어. 시스템 설정 → 언어 및 지역 → 앱별 언어와 같은 값(앱 도메인의 AppleLanguages)을 쓴다.
/// UI와 MagicClipCore의 메시지가 모두 같은 번들 지역화를 따르도록 다시 열 때 적용한다.
private struct SettingsView: View {
    @State private var language = (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String])?
        .first.map { String($0.prefix(2)) } ?? ""
    @State private var changed = false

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
        .frame(width: 360)
    }
}
