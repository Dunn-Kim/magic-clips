// 결과 파일 전체를 디코드해 오류를 찾는다.

import Foundation

extension Tools {
    /// 비디오 전체를 디코드한다. -xerror: 디코드 오류가 하나라도 있으면 실패한다.
    func checkDecodes(_ url: URL) async throws {
        try await run(ffmpeg, ["-nostdin", "-v", "error", "-xerror"] + decoderThreads(threads) + ["-i", url.path, "-map", "0:V:0", "-f", "null", "-"])
    }
}
