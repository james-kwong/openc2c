//
//  ServerViewModel+C2CHandler+ConnectedHost.swift
//  openc2c
//
//  Created by BB on 6/19/23.
//

import Foundation
import NIO

extension ServerViewModel.C2CHandler {
    struct ConnectedHost: Hashable, Identifiable {
        private let channel: Channel
        
        var id: ObjectIdentifier {
            ObjectIdentifier(channel)
        }
        
        var address: String {
            return channel.remoteAddress?.description ?? "Unknown remote address"
        }
        
        var identifierString: String {
            let hashed = id.hashValue & 0xFFFFFFFF
            
            // Hex, padded with leading zeros, minimum of 8 hex-digits
            return String(format: "%08X", hashed)
        }
        
        init(channel: Channel) {
            self.channel = channel
        }
        
        func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }
        
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.channel === rhs.channel
        }
    }
}
