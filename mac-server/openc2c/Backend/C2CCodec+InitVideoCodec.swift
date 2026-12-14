//
//  C2CCodec+InitVideoCodec.swift
//  openc2c
//
//  Created by BB on 6/15/23.
//

import Foundation

extension C2CCodec {
    init(videoCodec: VideoCodec) {
        switch videoCodec {
        case .h264:
            self = .H264
        case .hevc:
            self = .HEVC
        }
    }
}
