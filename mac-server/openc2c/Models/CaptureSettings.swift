//
//  CaptureSettings.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation

struct CaptureSettings {
    var displayName: String?
    
    var videoSettings: VideoSettings
    var audioSettings: AudioSettings
}

extension CaptureSettings : Hashable {
    
}

extension CaptureSettings : Codable {
    
}
