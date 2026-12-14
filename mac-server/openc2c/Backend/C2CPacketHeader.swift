//
//  C2CPacketHeader.swift
//  openc2c
//
//  Created by BB on 3/31/23.
//

import Foundation

struct C2CPacketHeader {
    private static let lengthMask: UInt64 = 0x00FFFFFFFFFFFFFF

    let type: C2CPacketType
    let length: UInt64

    var value: UInt64 {
        return (UInt64(type.rawValue) << 56) | length
    }

    init(type: C2CPacketType, length: UInt64) {
        precondition(length <= Self.lengthMask)
        
        self.type = type
        self.length = length
    }

    init?(value: UInt64) {
        guard let type = C2CPacketType(rawValue: UInt8(value >> 56)) else {
            return nil
        }

        self.type = type
        self.length = value & Self.lengthMask
    }
}

extension C2CPacketHeader : Hashable {
    
}

extension C2CPacketHeader : Codable {
    
}
