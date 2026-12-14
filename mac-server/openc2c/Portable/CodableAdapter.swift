//
//  CodableAdapter.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation

@propertyWrapper
struct CodableAdapter<Value> where Value: Codable {
    var wrappedValue: Value
}

extension CodableAdapter : RawRepresentable {
    var rawValue: String {
        let encoded: String? = try? JSONEncoder.encode(wrappedValue)
        return encoded ?? ""
    }
    
    init?(rawValue: String) {
        guard let value = try? JSONDecoder.decode(Value.self, from: rawValue) else {
            return nil
        }
        
        self.init(wrappedValue: value)
    }
}
