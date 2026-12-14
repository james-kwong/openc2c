//
//  NSScreen+DisplayID.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation
import AppKit

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[.screenNumber] as? CGDirectDisplayID
    }
}
