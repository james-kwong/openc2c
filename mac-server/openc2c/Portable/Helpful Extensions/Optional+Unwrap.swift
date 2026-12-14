//
//  Optional+Unwrap.swift
//  openc2c
//
//  Created by BB on 4/2/23.
//

import Foundation

extension Optional {
    func unwrap(message: @autoclosure () -> String) -> Wrapped {
        guard let self else {
            fatalError(message())
        }
        
        return self
    }
}
