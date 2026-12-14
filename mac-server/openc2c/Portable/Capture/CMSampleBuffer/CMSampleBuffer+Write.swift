//
//  CMSampleBuffer+Write.swift
//  openc2c
//
//  Created by BB on 6/9/23.
//

import Foundation
import CoreMedia
import NIOCore

extension CMSampleBuffer {
    func write(to buffer: inout ByteBuffer, videoCodec: VideoCodec) throws -> Int {
        let originalWriterIndex = buffer.writerIndex
        
        guard let dataBuffer = dataBuffer else {
            throw CMSampleBufferWriteError.noDataBuffer
        }
        
        guard let formatDescription = formatDescription else {
            throw CMSampleBufferWriteError.noFormatDescription
        }
        
        guard let nalUnitHeaderLength = formatDescription.nalUnitHeaderLength else {
            throw CMSampleBufferWriteError.noNalUnitHeaderLength
        }
        
        // MARK: Make sure to change any instances that we use the hard coded size of 4 (nalu length is UInt32)
        guard nalUnitHeaderLength == 4 else {
            throw CMSampleBufferWriteError.unsupportedNalUnitHeaderLength
        }
        
        let sampleAttachments = sampleAttachments
        let numberSampleAttachments = sampleAttachments.count
        
        if numberSampleAttachments == 0 {
            // TODO: In ffmpeg, if there're no attachments, they just say it's a keyFrame
            // https://ffmpeg.org/doxygen/trunk/videotoolboxenc_8c_source.html (vtenc_get_frame_info)
            throw CMSampleBufferWriteError.noSampleAttachments
        }
        else if numberSampleAttachments > 1 {
            throw CMSampleBufferWriteError.tooManySampleAttachments
        }
        
        guard let sampleAttachment = sampleAttachments.first else {
            preconditionFailure("sampleAttachments.count should be 1, but sampleAttachments.first was nil")
        }
        
        var isIFrame = true
        if let notSync = sampleAttachment[.notSync] as? Bool {
            isIFrame = !notSync
        }
        
        // Only send SPS & PPS before an I-Frame
        if isIFrame {
            var status: OSStatus
            
            var numberOfParameterSets = 0
            
            status = formatDescription.getVideoParameterSetAtIndex(codec: videoCodec, parameterSetIndex: 0, parameterSetPointerOut: nil, parameterSetSizeOut: nil, parameterSetCountOut: &numberOfParameterSets, nalUnitHeaderLengthOut: nil)
            guard status == noErr else {
                throw CMSampleBufferWriteError.getParameterSetFailed(status: status)
            }
            
            for parameterSetIndex in 0..<numberOfParameterSets {
                var parameterSet: UnsafePointer<UInt8>?
                var parameterSetSize = 0
                
                status = formatDescription.getVideoParameterSetAtIndex(codec: videoCodec, parameterSetIndex: parameterSetIndex, parameterSetPointerOut: &parameterSet, parameterSetSizeOut: &parameterSetSize, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil)
                guard status == noErr else {
                    throw CMSampleBufferWriteError.getParameterSetFailed(status: status)
                }
                
                guard let parameterSet else {
                    throw CMSampleBufferWriteError.getParameterSetFailed(status: status) // throw with noErr, we will know that means that parameterSet is nullptr
                }
                
                // MARK: I think we have to write the start codes here too
                // But it appears the parameter sets don't have length prefixes
                
//                if parameterSetSize >= 4 {
//                    var s: UInt32 = 0
//                    memcpy(&s, parameterSet, 4)
//
//                    s = CFSwapInt32BigToHost(s)
//                    print("Actual: \(parameterSetSize) S: \(s)")
//                }
                
                buffer.writeBytes(VideoCodec.startCode)
                buffer.writeBytes(UnsafeRawBufferPointer(start: parameterSet, count: parameterSetSize))
            }
        }
        
        let dataLength = dataBuffer.dataLength
        guard dataLength > 0 else {
            return buffer.writerIndex - originalWriterIndex
        }
        
        var bufferIndex = buffer.writerIndex
        
        try buffer.writeWithUnsafeMutableBytes(minimumWritableBytes: dataLength) { ptr in
            guard let baseAddress = ptr.baseAddress else {
                throw CMSampleBufferWriteError.dataBufferCopyFailed(status: kCMBlockBufferNoErr)
            }
            
            // A copy from the dataBuffer is required, because while CMBlockBufferGetDataPointer gives a direct pointer to the data, and we could technically find a way to send that pointer with no copy to SwiftNIO, the problem is that SwiftNIO is asynchronous.
            // So once we write the pointer to SwiftNIO, then this method returns, then the CMSampleBuffer is deallocated. When it's deallocated, the pointer becomes invalid.
            
            // We could still use CMBlockBufferGetDataPointer and manually copy over chunks of data while changing out the length codes, but the problem is that CMBlockBufferGetDataPointer could return multiple pointers, and we would have to add some type of streaming logic for that.
            // That would be cumbersome & annoying, and the benefit over simply copying all the data in one shot, and then changing out the length codes isn't much.
            
            let status = CMBlockBufferCopyDataBytes(dataBuffer, atOffset: 0, dataLength: dataLength, destination: baseAddress)
            guard status == kCMBlockBufferNoErr else {
                throw CMSampleBufferWriteError.dataBufferCopyFailed(status: status)
            }
            
            return dataLength
        }

        assert(bufferIndex + dataLength == buffer.writerIndex)
        
        // According to authoritative sources, like chromium and ffmpeg, it seems as if the CMBlockBuffer already contains any emulation bytes.
        // By this I mean that Chromium & FFMPEG both don't bother escaping out the dataBuffer.
        // FFMPEG has specialized functions that insert emulation prevention codes, and it's called when writing SEI (caption) data, but they don't bother calling it on the CMBlockBuffer's data.
        
        // https://chromium.googlesource.com/external/webrtc/+/ad34dbe934/webrtc/modules/video_coding/codecs/h264/h264_video_toolbox_nalu.cc
        // https://ffmpeg.org/doxygen/trunk/videotoolboxenc_8c_source.html (in copy_replace_length_codes, write_sei, copy_emulation_prev)
        
        while bufferIndex <= buffer.writerIndex - 4 {
            let naluLength = buffer.getInteger(at: bufferIndex, endianness: .big, as: UInt32.self).unwrap(message: "buffer.getInteger failed (there wasn't enough room). This should be impossible.")
            
            assert(VideoCodec.startCode.count == 4)
            buffer.setBytes(VideoCodec.startCode, at: bufferIndex)
            
            bufferIndex += 4 + Int(naluLength)
        }
        
        return buffer.writerIndex - originalWriterIndex
    }
}
