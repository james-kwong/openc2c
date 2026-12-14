//
//  C2CPacket.swift
//  openc2c
//
//  Created by BB on 6/7/23.
//

import Foundation
import NIOCore

struct C2CPacket {
    /// The header of this C2CPacket.
    let header: C2CPacketHeader
    
    /// The packet data of this C2CPacket.
    /// At readerIndex - 8 exists the C2CPacketHeader value in big-endian format.
    let data: ByteBuffer
    
    /// Create a C2CPacket with the specified header and data.
    /// At readerIndex of combinedData, must exist the value of header in big-endian format.
    init(header: C2CPacketHeader, combinedData: ByteBuffer) {
        var data = combinedData
        data.moveReaderIndex(forwardBy: MemoryLayout<UInt64>.size)
        
        self.header = header
        self.data = data
    }
}

extension C2CPacket {
    /// The combined packet data of this C2CPacket.
    /// At readerIndex exists the C2CPacketHeader value in big-endian format, followed by the packet data.
    var combinedData: ByteBuffer {
        var combinedData = data
        combinedData.moveReaderIndex(to: combinedData.readerIndex - MemoryLayout<UInt64>.size)
        
        return combinedData
    }
}
