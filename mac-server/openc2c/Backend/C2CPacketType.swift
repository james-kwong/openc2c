//
//  C2CPacketType.swift
//  openc2c
//
//  Created by BB on 3/31/23.
//

import Foundation

enum C2CPacketType: UInt8 {
    case InitialConfig = 0
    
    case VideoFrame = 1
    
    case MouseMoved = 2
    case MouseDown = 3
    case MouseUp = 4
    case MouseScroll = 5
    
    case KeyDown = 6
    case KeyUp = 7
}

extension C2CPacketType : Hashable {
    
}

extension C2CPacketType : Codable {
    
}
