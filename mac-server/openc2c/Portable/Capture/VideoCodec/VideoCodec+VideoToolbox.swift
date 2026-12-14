//
//  VideoCodec+VideoToolbox.swift
//  openc2c
//
//  Created by BB on 6/15/23.
//

import Foundation
import VideoToolbox

extension VideoCodec {
    var standardProfileLevel: CFString {
        switch self {
        case .h264:
            return kVTProfileLevel_H264_Main_AutoLevel
        case .hevc:
            return kVTProfileLevel_HEVC_Main_AutoLevel
        }
    }
}
