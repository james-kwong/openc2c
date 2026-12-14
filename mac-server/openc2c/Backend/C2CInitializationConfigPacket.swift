//
//  C2CInitializationConfigPacket.swift
//  openc2c
//
//  Created by BB on 6/17/23.
//

import Foundation
import NIO

struct C2CInitializationConfigPacket {
    let codec: C2CCodec
    
    let width: Int32
    let height: Int32
}

extension C2CInitializationConfigPacket {
    static let writtenSize = MemoryLayout<UInt8>.size + (2 * MemoryLayout<Int32>.size)
    
    func write(to buffer: inout ByteBuffer) -> Int {
        buffer.writeInteger(codec.rawValue, endianness: .big, as: UInt8.self)
        buffer.writeInteger(width, endianness: .big, as: Int32.self)
        buffer.writeInteger(height, endianness: .big, as: Int32.self)
        
        return Self.writtenSize
    }
}

extension C2CInitializationConfigPacket: Hashable {
    
}

extension C2CInitializationConfigPacket : Codable {
    
}
