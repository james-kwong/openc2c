//
//  ByteBuffer+FloatingPoint.swift
//  openc2c
//
//  Created by BB on 6/21/23.
//

import Foundation
import NIOCore

extension ByteBuffer {
    public func getFloat32(at index: Int, endianness: Endianness = Endianness.big) -> Float32? {
        guard let bitPattern = getInteger(at: index, endianness: endianness, as: UInt32.self) else {
            return nil
        }
        
        return Float32(bitPattern: bitPattern)
    }
    
    public func getFloat64(at index: Int, endianness: Endianness = Endianness.big) -> Float64? {
        guard let bitPattern = getInteger(at: index, endianness: endianness, as: UInt64.self) else {
            return nil
        }
        
        return Float64(bitPattern: bitPattern)
    }
    
    public mutating func readFloat32(endianness: Endianness = .big) -> Float32? {
        guard let result = getFloat32(at: readerIndex, endianness: endianness) else {
            return nil
        }
        
        moveReaderIndex(forwardBy: MemoryLayout<Float32>.size)
        return result
    }
    
    public mutating func readFloat64(endianness: Endianness = .big) -> Float64? {
        guard let result = getFloat64(at: readerIndex, endianness: endianness) else {
            return nil
        }
        
        moveReaderIndex(forwardBy: MemoryLayout<Float64>.size)
        return result
    }
}
