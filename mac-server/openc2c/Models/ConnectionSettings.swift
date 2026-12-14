//
//  ConnectionSettings.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation

struct ConnectionSettings {
    var host: String
    var port: Int
    
    var numberOfThreads: Int
    var maximumPendingConnections: Int
}

extension ConnectionSettings : Hashable {
    
}

extension ConnectionSettings : Codable {
    
}
