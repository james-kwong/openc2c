//
//  KeyCode.swift
//  openc2c
//
//  Created by BB on 5/1/23.
//

import Foundation

enum KeyCode: Hashable {
    case dependent(DependentKeyCode)
    case independent(IndependentKeyCode)
}
