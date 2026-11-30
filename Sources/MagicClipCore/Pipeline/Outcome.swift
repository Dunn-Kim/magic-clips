// 앱에 공개하는 처리 결과·단계·진행률 타입.

public enum Outcome: Sendable, Equatable {
    case done(before: Int64, after: Int64, note: String?)
    case skipped(String)
    case failed(String)
}

/// 처리 중인 단계. 인코딩 단계만 진행률과 속도를 안다.
public enum Stage: Sendable, Equatable {
    case analyzing
    case searching
    case encoding(EncodeProgress)
    case verifying
}

public struct EncodeProgress: Sendable, Equatable {
    /// 0...1
    public var fraction: Double = 0
    /// 초당 인코딩 프레임 수.
    public var fps: Double?
    /// 재생 속도 대비 배속 (2.0 = 실시간의 2배).
    public var speed: Double?
    /// 인코딩이 끝날 때까지 남은 시간(초). 배속을 알아야 계산된다.
    public var eta: Double?
}
