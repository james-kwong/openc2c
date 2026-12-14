//
//  SCDisplay+LocalizedName.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation
import ScreenCaptureKit

extension SCDisplay {
    var localizedName: String? {
        NSScreen.screens.first(where: {
            $0.displayID == self.displayID
        })?.localizedName
    }
}
