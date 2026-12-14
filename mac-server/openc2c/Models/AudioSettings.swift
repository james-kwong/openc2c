//
//  AudioSettings.swift
//  openc2c
//
//  Created by BB on 6/15/23.
//

import Foundation

struct AudioSettings {
    var isEnabled: Bool
    var sampleRate: Int
    var channelCount: Int
}

extension AudioSettings : Hashable {
    
}

extension AudioSettings : Codable {
    
}
