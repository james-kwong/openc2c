//
//  Color+Adjust.swift
//  openc2c
//
//  Created by BB on 2/25/23.
//

import SwiftUI

extension Color {
    // Reference: https://stackoverflow.com/a/71689567
    
    /// Increases the specified components of this Color by a percentage
    /// ```
    /// color.adjust(brightness: 0.3) // Increases the brightness of the color by 30%
    /// ```
    func adjust(hue percentHue: CGFloat = 0, saturation percentSaturation: CGFloat = 0, brightness percentBrightness: CGFloat = 0, opacity percentOpacity: CGFloat = 0) -> Color {
        guard let nsColor = NSColor(self).usingColorSpace(.deviceRGB) else {
            return self
        }
        
        var hue = CGFloat.zero
        var saturation = CGFloat.zero
        var brightness = CGFloat.zero
        var alpha = CGFloat.zero
        
        nsColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        
        return Color(
            hue: hue + (hue * percentHue),
            saturation: saturation + (saturation * percentSaturation),
            brightness: brightness + (brightness * percentBrightness),
            opacity: alpha + (alpha * percentOpacity)
        )
    }
}
