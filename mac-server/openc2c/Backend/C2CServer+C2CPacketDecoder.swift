//
//  C2CServer+C2CPacketDecoder.swift
//  openc2c
//
//  Created by BB on 6/7/23.
//

import Foundation
import NIO

extension C2CServer {
    class C2CPacketDecoder: ByteToMessageDecoder {
        enum DecodeError: Error {
            case invalidPacketHeader
        }
        
        typealias InboundIn = ByteBuffer
        typealias InboundOut = C2CPacket
        
        func decode(context: ChannelHandlerContext, buffer: inout ByteBuffer) throws -> DecodingState {
            guard let headerValue = buffer.getInteger(at: buffer.readerIndex, endianness: .big, as: UInt64.self) else {
                return .needMoreData
            }
            
            guard let header = C2CPacketHeader(value: headerValue) else {
                throw DecodeError.invalidPacketHeader
            }
            
            // The direct cast to Int is OK, because a C2CPacketHeader.length will never exceed Int64's max value
            // However, on 32 bit platforms it could, but IDC
            let packetBufferLength = MemoryLayout<UInt64>.size + Int(header.length)
            
            guard let packetBuffer = buffer.getSlice(at: buffer.readerIndex, length: packetBufferLength) else {
                return .needMoreData
            }
            
            // Success, now we can advance
            buffer.moveReaderIndex(forwardBy: packetBufferLength)
            
            context.fireChannelRead(self.wrapInboundOut(C2CPacket(header: header, combinedData: packetBuffer)))
            return .continue
        }
    }
}
