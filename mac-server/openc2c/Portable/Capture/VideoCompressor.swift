//
//  VideoCompressor.swift
//  openc2c
//
//  Created by BB on 3/26/23.
//

import Foundation
import VideoToolbox

// May be called on a different thread
private func VideoCompressor_outputCallback(outputCallbackRefCon: UnsafeMutableRawPointer?, sourceFrameRefCon: UnsafeMutableRawPointer?, status: OSStatus, infoFlags: VTEncodeInfoFlags, sampleBuffer: CMSampleBuffer?) {
    guard let outputCallbackRefCon, status == noErr, let sampleBuffer else {
        return
    }
    
    let output = Unmanaged<VideoCompressor.Output>.fromOpaque(outputCallbackRefCon).takeUnretainedValue()
    output.delegate?.videoCompressorDidOutputSampleBuffer(sampleBuffer)
}

protocol VideoCompressorDelegate: AnyObject {
    /// May be called on a different thread.
    func videoCompressorDidOutputSampleBuffer(_ sampleBuffer: CMSampleBuffer)
}

class VideoCompressor {
    fileprivate class Output {
        weak var delegate: VideoCompressorDelegate?
    }
    
    enum Error: Swift.Error {
        case failedToCreateSession(status: OSStatus)
        case failedToConfigureSession(status: OSStatus)
        case failedToPrepareSession(status: OSStatus)
        
        case encodeFrameHadNoImageBuffer
        case encodeFrameFailed(status: OSStatus)
    }
    
    private let session: VTCompressionSession
    private let output: Output

    /// This property is thread-safe.
    let width: Int
    
    /// This property is thread-safe.
    let height: Int
    
    /// This property is thread-safe.
    let codec: VideoCodec
    
    /// This property can only be safely changed **before** the first call to encode is made.
    weak var delegate: VideoCompressorDelegate? {
        get { output.delegate }
        set { output.delegate = newValue }
    }
    
    init(width: Int, height: Int, codec: VideoCodec, encoderSpecification: CFDictionary, sessionProperties: CFDictionary) throws {
        let output = Output()
        let refcon = Unmanaged.passUnretained(output).toOpaque()
        
        var compressionSession: VTCompressionSession?
        var status = VTCompressionSessionCreate(
            allocator: nil,
            width: Int32(width),
            height: Int32(height),
            codecType: codec.cmType,
            encoderSpecification: encoderSpecification,
            imageBufferAttributes: nil, // TODO: Provide imageBufferAttributes
            compressedDataAllocator: nil,
            outputCallback: VideoCompressor_outputCallback,
            refcon: refcon,
            compressionSessionOut: &compressionSession
        )
        
        guard let compressionSession, status == noErr else {
            throw Error.failedToCreateSession(status: status)
        }
        
        status = VTSessionSetProperties(compressionSession, propertyDictionary: sessionProperties)
        guard status == noErr else {
            throw Error.failedToConfigureSession(status: status)
        }
        
        status = VTCompressionSessionPrepareToEncodeFrames(compressionSession)
        guard status == noErr else {
            throw Error.failedToPrepareSession(status: status)
        }
        
        session = compressionSession
        self.output = output
        
        self.width = width
        self.height = height
        self.codec = codec
    }
    
    /// It is invalid to deinitialize a VideoCompressor without first calling shutdown()
    deinit {
        
    }
    
    /// This method is not thread safe.
    func encode(sampleBuffer: CMSampleBuffer, forceKeyFrame: Bool) throws {
        guard let imageBuffer = sampleBuffer.imageBuffer else {
            throw Error.encodeFrameHadNoImageBuffer
        }
        
        // TODO: Watch WWDC on the presentationTimeStamp and duration
        
        let presentationTimeStamp = sampleBuffer.presentationTimeStamp
        let duration = sampleBuffer.duration
        
        let frameProperties: CFDictionary = [
            kVTEncodeFrameOptionKey_ForceKeyFrame: forceKeyFrame.cfBool
        ] as CFDictionary
        
        let status = VTCompressionSessionEncodeFrame(
            session,
            imageBuffer: imageBuffer,
            presentationTimeStamp: presentationTimeStamp,
            duration: duration,
            frameProperties: frameProperties,
            sourceFrameRefcon: nil,
            infoFlagsOut: nil
        )
        
        guard status == noErr else {
            throw Error.encodeFrameFailed(status: status)
        }
    }
    
    /// This method is not thread safe.
    /// This method waits for all frames to be emitted (and waits for the output handlers to finish executing)
    func shutdown() {
        // VTCompressionSessionCompleteFrames waits synchronously for all the frames to finish, which **should** include waiting for the calls to the output handler to return (therefore output won't deallocate when the output handler is accessing it).
        // We tested it, and it does in fact seem like both VTCompressionSessionCompleteFrames and VTCompressionSessionInvalidate wait for the output handler to finish executing. This makes sense because 1. In VideoToolbox Google Group Chat's, people said VTCompressionSessionInvalidate joins each thread, and also because assuming VideoToolbox owns the thread that runs the output capture, in order to destruct those threads, you have to join them first.
        
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        VTCompressionSessionInvalidate(session)
    }
}

extension VideoCompressor {
    static let defaultMaxFrameDelayCount = kVTUnlimitedFrameDelayCount
    
    // TODO: Allow configuring some properties as nil, which indicates that they are left as default.
    
    // TODO: Check other properties that we may want to allow configuring, e.g. whether hardware acceleration is REQUIRED.
    static func standardEncoderSpecification(lowLatency: Bool) -> CFDictionary {
        let encoderSpecification: CFDictionary = [
            kVTVideoEncoderSpecification_EnableHardwareAcceleratedVideoEncoder: kCFBooleanTrue,
            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: lowLatency.cfBool
        ] as CFDictionary
        
        return encoderSpecification
    }
    
    // TODO: Check other properties, like MaxKeyFrameInterval, ConstantBitRate, H264EntropyMode, MaximizePowerEfficiency, and everything below Per-Frame configuration MAY need checking
    static func standardSessionProperties(frameReordering: Bool, averageBitRate: Int, profileLevel: CFString, maxFrameDelayCount: Int, realTime: Bool, frameRate: Int, prioritizeSpeed: Bool) -> CFDictionary {
        let properties: CFDictionary = [
            kVTCompressionPropertyKey_AllowFrameReordering: frameReordering.cfBool,
            kVTCompressionPropertyKey_AverageBitRate: averageBitRate as CFNumber,
            kVTCompressionPropertyKey_ProfileLevel: profileLevel,
            kVTCompressionPropertyKey_MaxFrameDelayCount: maxFrameDelayCount as CFNumber,
            kVTCompressionPropertyKey_RealTime: realTime.cfBool,
            kVTCompressionPropertyKey_ExpectedFrameRate: frameRate as CFNumber,
            kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality: prioritizeSpeed.cfBool
        ] as CFDictionary
        
        return properties
    }
}

extension Bool {
    fileprivate var cfBool: CFBoolean {
        return self ? kCFBooleanTrue : kCFBooleanFalse
    }
}
