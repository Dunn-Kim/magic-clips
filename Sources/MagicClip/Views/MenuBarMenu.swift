// 메뉴 막대 메뉴: 진행 요약, 창 열기, 종료.

import AppKit
import SwiftUI

struct MenuBarMenu: View {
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
