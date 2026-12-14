//
//  VideoCodec+CoreMedia.swift
//  openc2c
//
//  Created by BB on 6/5/23.
//

import Foundation
import CoreMedia

extension VideoCodec {
    var cmType: CMVideoCodecType {
        switch self {
        case .h264:
            return kCMVideoCodecType_H264
        case .hevc:
            return kCMVideoCodecType_HEVC
        }
    }
}

extension CMVideoFormatDescription {
    func getVideoParameterSetAtIndex(
        codec: VideoCodec,
        parameterSetIndex: Int,
        parameterSetPointerOut: UnsafeMutablePointer<UnsafePointer<UInt8>?>?,
        parameterSetSizeOut: UnsafeMutablePointer<Int>?,
        parameterSetCountOut: UnsafeMutablePointer<Int>?,
        nalUnitHeaderLengthOut: UnsafeMutablePointer<Int32>?
    ) -> OSStatus {
        switch codec {
        case .h264:
            return CMVideoFormatDescriptionGetH264ParameterSetAtIndex(self, parameterSetIndex: parameterSetIndex, parameterSetPointerOut: parameterSetPointerOut, parameterSetSizeOut: parameterSetSizeOut, parameterSetCountOut: parameterSetCountOut, nalUnitHeaderLengthOut: nalUnitHeaderLengthOut)
        case .hevc:
            return CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(self, parameterSetIndex: parameterSetIndex, parameterSetPointerOut: parameterSetPointerOut, parameterSetSizeOut: parameterSetSizeOut, parameterSetCountOut: parameterSetCountOut, nalUnitHeaderLengthOut: nalUnitHeaderLengthOut)
        }
    }
}

extension VideoCodec {
    static let startCode: ContiguousArray<UInt8> = [0x00, 0x00, 0x00, 0x01]
}
