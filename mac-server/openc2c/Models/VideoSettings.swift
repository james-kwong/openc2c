//
//  VideoSettings.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation

struct VideoSettings {
    var automaticSize: Bool
    var width: Int
    var height: Int
    
    var queueDepth: Int
    var fps: Int
    
    var codec: VideoCodec
    var lowLatency: Bool
    
    var averageBitrate: Int
    
    var automaticMaxFrameDelayCount: Bool
    var maxFrameDelayCount: Int
    
    var prioritizeSpeed: Bool
}

extension VideoSettings : Hashable {
    
}

extension VideoSettings : Codable {
    
}
