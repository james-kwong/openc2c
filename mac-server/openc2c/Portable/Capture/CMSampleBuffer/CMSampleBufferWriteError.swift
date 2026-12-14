//
//  CMSampleBufferWriteError.swift
//  openc2c
//
//  Created by BB on 6/10/23.
//

import Foundation

enum CMSampleBufferWriteError: Error {
    case noDataBuffer, noFormatDescription, noNalUnitHeaderLength, unsupportedNalUnitHeaderLength, noSampleAttachments, tooManySampleAttachments
    
    case getParameterSetFailed(status: OSStatus)
    
    case dataBufferCopyFailed(status: OSStatus)
}
