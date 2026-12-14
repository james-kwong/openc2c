//
//  VideoCodec.swift
//  openc2c
//
//  Created by BB on 3/22/23.
//

import Foundation

enum VideoCodec {
    case h264, hevc
}

extension VideoCodec: Hashable {
    
}

extension VideoCodec: Codable {
    
}

extension VideoCodec: CaseIterable {
    
}

extension VideoCodec: RawRepresentable {
    typealias RawValue = String
    
    var rawValue: String {
        switch self {
        case .h264:
            return "h264"
        case .hevc:
            return "hevc"
        }
    }
    
    init?(rawValue: String) {
        switch rawValue {
        case "h264":
            self = .h264
        case "hevc":
            self = .hevc
        default:
            return nil
        }
    }
}
