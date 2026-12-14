//
//  JSONDecoder+Helpers.swift
//  openc2c
//
//  Created by BB on 6/19/23.
//

import Foundation

extension JSONDecoder {
    enum DecodeFromStringError: Error {
        case invalidStringDataConversion
    }
    
    func decode<T>(_ type: T.Type, from string: String) throws -> T where T: Decodable {
        guard let data = string.data(using: .utf8) else {
            throw DecodeFromStringError.invalidStringDataConversion
        }
        
        return try decode(type, from: data)
    }
    
    static func decode<T>(_ type: T.Type, from data: Data) throws -> T where T: Decodable {
        let decoder = JSONDecoder()
        return try decoder.decode(type, from: data)
    }
    
    static func decode<T>(_ type: T.Type, from string: String) throws -> T where T: Decodable {
        let decoder = JSONDecoder()
        return try decoder.decode(type, from: string)
    }
}
