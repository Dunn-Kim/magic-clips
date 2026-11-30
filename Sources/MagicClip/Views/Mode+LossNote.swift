// 모드별 변환 손실 안내 문구(모드 옆 ! 팝오버).

import Foundation
import MagicClipCore

extension Mode {
    /// 변환으로 생기는 손실. 두 모드 공통: 손실 압축 재인코딩이며 목표는 샘플 평균 VMAF 96이다.
    var lossNote: String {
        switch self {
        case .fast:
            String(localized: """
            HEVC 하드웨어(VideoToolbox) 변환 시 손실
            • 손실 압축 재인코딩: 목표 VMAF 96(샘플 평균)이라 대부분 구분하기 어렵지만, 어두운 장면의 밴딩, 필름 입자·미세한 질감이 뭉개질 수 있습니다.
            • 하드웨어 인코더는 같은 화질에서 소프트웨어보다 파일이 커서, 이미 효율적인 원본은 절감 부족으로 건너뜁니다.
            • 타임코드 등 데이터 스트림은 빠집니다. 오디오·자막·챕터·커버 아트는 그대로입니다.
            """)
        case .max:
            String(localized: """
            AV1(SVT-AV1) 변환 시 손실
            • 손실 압축 재인코딩: 목표 VMAF 96(샘플 평균). AV1은 필름 입자·노이즈를 매끄럽게 만들고 어두운 영역의 디테일을 줄이는 경향이 있습니다.
            • 매우 느립니다. 4K 영화는 몇 시간 걸릴 수 있습니다.
            • M3 이전 Mac과 구형 기기는 AV1 하드웨어 재생을 못 해 QuickTime에서 열리지 않을 수 있습니다.
            • MOV 원본은 MP4로 저장되고, 타임코드 등 데이터 스트림은 빠집니다.
            """)
        }
    }
}
