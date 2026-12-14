//
//  Collection+Single.swift
//  openc2c
//
//  Created by BB on 6/14/23.
//

import Foundation

extension Collection {
    var single: Element? {
        let startIndex = startIndex
        let endIndex = endIndex
        
        // Check for empty
        guard startIndex != endIndex else {
            return nil
        }
        
        // We contain at least one element
        assert(startIndex < endIndex)
        
        let secondIndex = index(after: startIndex)
        guard secondIndex == endIndex else {
            return nil
        }
        
        return self[startIndex]
    }
    
    func single(where predicate: (Self.Element) throws -> Bool) rethrows -> Element? {
        var result: Element? = nil
        
        for element in self {
            if try predicate(element) {
                if result != nil {
                    return nil
                }
                
                result = element
            }
        }
        
        return result
    }
}
