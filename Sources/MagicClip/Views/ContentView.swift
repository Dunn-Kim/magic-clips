// 메인 창: 모드 선택, 파일 목록, 시작·취소.

import MagicClipCore
import SwiftUI

struct ContentView: View {
    @Bindable var queue: Queue
    @State private var showLossNote = false
    @State private var importing = false
    @AppStorage(trashOriginalKey) private var trashOriginal = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let problem = queue.toolProblem {
                Text(problem).foregroundStyle(.red).textSelection(.enabled)  // 설치 명령을 복사할 수 있게
            }
            HStack {
                Picker("모드", selection: $queue.mode) {
                    Text("빠름 (HEVC 하드웨어)").tag(Mode.fast)
                    Text("고압축 (AV1)").tag(Mode.max)
                }
                .pickerStyle(.segmented)
                .disabled(queue.running != nil)
                // .help() 툴팁은 이 앱에서 표시되지 않아(실사용 확인) 마우스를 올리거나 누르면 팝오버로 보여 준다.
                Button { showLossNote.toggle() } label: {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .onHover { showLossNote = $0 }
                .popover(isPresented: $showLossNote, arrowEdge: .bottom) {
                    Text(queue.mode.lossNote)
                        .font(.system(size: 14))
                        .frame(width: 380, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding()
                }
                .accessibilityLabel("변환 손실 안내")
            }

            if !queue.items.isEmpty {
                HStack(spacing: 10) {
                    Text("대기 \(queue.pendingCount) · 완료 \(queue.finishedCount)/\(queue.items.count)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .fixedSize()
                    if queue.running != nil {
                        ProgressView(value: queue.overallFraction)
                    }
                }
            }

            List(queue.items) { ItemRow(item: $0) }
                .overlay {
                    if queue.items.isEmpty {
                        Text("영상 파일을 끌어다 놓거나 \"파일 추가…\"로 여러 개를 고르세요").foregroundStyle(.secondary)
                    }
                }
                .dropDestination(for: URL.self) { urls, _ in
                    queue.add(urls)
                    return true
                }

            HStack {
                Toggle("성공하면 원본을 휴지통으로", isOn: $trashOriginal)
                Spacer()
                Button("기록 지우기") { queue.clearFinished() }
                    .disabled(queue.finishedCount == 0)
                Button("파일 추가…") { importing = true }
                    .keyboardShortcut("o")
                if queue.running == nil {
                    Button("시작") { queue.start() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(queue.toolProblem != nil || !queue.items.contains(where: \.pending))
                } else {
                    Button("취소") { queue.cancel() }
                }
            }
        }
        .font(.system(size: 14))  // 한글 본문 가독성
        .padding()
        .frame(minWidth: 640, minHeight: 400)
        .fileImporter(isPresented: $importing, allowedContentTypes: videoTypes, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { queue.add(urls) }
        }
        .task { queue.toolProblem = await queue.tools.problem() }
    }
}
