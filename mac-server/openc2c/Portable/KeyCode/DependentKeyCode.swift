//
//  DependentKeyCode.swift
//  openc2c
//
//  Created by BB on 6/7/23.
//

import Foundation

struct DependentKeyCode: Hashable {
    let value: String
    
    init(value: String) {
        self.value = value.uppercased()
    }
}
