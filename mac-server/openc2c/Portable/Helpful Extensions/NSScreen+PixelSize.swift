//
//  NSScreen+PixelSize.swift
//  openc2c
//
//  Created by BB on 6/15/23.
//

import Foundation
import AppKit

extension NSScreen {
    var pixelSize: (width: Int, height: Int) {
        let scaleFactor = backingScaleFactor
        
        let width = Int(frame.size.width * scaleFactor)
        let height = Int(frame.size.height * scaleFactor)
        
        return (width: width, height: height)
    }
    
    var pixelWidth: Int {
        pixelSize.width
    }
    
    var pixelHeight: Int {
        pixelSize.height
    }
}
