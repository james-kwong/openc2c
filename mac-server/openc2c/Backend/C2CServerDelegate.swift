//
//  C2CServerDelegate.swift
//  openc2c
//
//  Created by BB on 6/7/23.
//

import Foundation
import NIOCore

protocol C2CServerDelegate: AnyObject {
    func clientConnected(_ client: Channel)
    func clientDisconnected(_ client: Channel)
    
    func readPacket(_ packet: C2CPacket)
}
