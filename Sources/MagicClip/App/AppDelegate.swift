// 앱 수명 주기: 창이 없으면 Dock에서 빠지고, 종료 전에 작업을 정리한다.

import AppKit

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
