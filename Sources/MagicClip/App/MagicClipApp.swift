// 앱 진입점: 메인 창, 메뉴 막대, 설정 창 장면.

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
