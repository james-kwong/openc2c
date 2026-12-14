//
//  JSONEncoder+Helpers.swift
//  openc2c
//
//  Created by BB on 6/19/23.
//

import Foundation

extension JSONEncoder {
    enum EncodeToStringError: Error {
        case invalidData
    }
    
    func encode<T>(_ value: T) throws -> String where T: Encodable {
        let data: Data = try encode(value)
        
        guard let string = String(data: data, encoding: .utf8) else {
            throw EncodeToStringError.invalidData
        }
        
        return string
    }
    
    // TODO: We could use a singleton JSONEncoder if it's thread safe
    // It seems in the source code for the encode function that returns Data specifically, it creates a new instance of
    // JSONEncoderImpl each time.
    
    static func encode<T>(_ value: T, outputFormatting: JSONEncoder.OutputFormatting = []) throws -> Data where T: Encodable {
        let encoder = JSONEncoder()
        encoder.outputFormatting = outputFormatting
        
        return try encoder.encode(value)
    }
    
    static func encode<T>(_ value: T, outputFormatting: JSONEncoder.OutputFormatting = []) throws -> String where T: Encodable {
        let encoder = JSONEncoder()
        encoder.outputFormatting = outputFormatting
        
        return try encoder.encode(value)
    }
}
