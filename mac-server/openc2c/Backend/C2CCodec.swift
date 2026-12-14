//
//  C2CCodec.swift
//  openc2c
//
//  Created by BB on 5/20/23.
//

import Foundation

enum C2CCodec: UInt8 {
    case H264 = 0
    case HEVC = 1
}

extension C2CCodec: Hashable {
    
}

extension C2CCodec: Codable {
    
}
