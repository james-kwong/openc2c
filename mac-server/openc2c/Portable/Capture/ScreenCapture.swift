//
//  ScreenCapture.swift
//  openc2c
//
//  Created by BB on 3/25/23.
//

import Foundation
import AppKit
import ScreenCaptureKit

protocol ScreenCaptureDelegate: AnyObject {
    /// Called on a different DispatchQueue
    func screenCaptureDidOutputSampleBuffer(_ sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType)
    
    /// May be called on a different DispatchQueue
    func screenCaptureDidStopWithError(_ error: Error)
}

class ScreenCapture {
    private class Output: NSObject, SCStreamDelegate, SCStreamOutput {
        weak var delegate: ScreenCaptureDelegate?
        
        func stream(_ stream: SCStream, didStopWithError error: Swift.Error) {
            delegate?.screenCaptureDidStopWithError(error)
        }
        
        func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
            delegate?.screenCaptureDidOutputSampleBuffer(sampleBuffer, of: type)
        }
    }
    
    enum Error: Swift.Error {
        case noPermission, invalidScreen
        case failedToAdd(output: SCStreamOutputType)
    }
    
    private let stream: SCStream
    private let output: Output
    
    private var videoQueue: DispatchQueue?
    private var audioQueue: DispatchQueue?
        
    // weak modifier on this computed property ensures that callers will get warnings if they don't hold a strong reference onto the assigned delegate (because it's weak, if they don't hold any references to the delegate, then it will be deallocated instantly)
    /// This property can only be safely changed **before** the ScreenCapture is started.
    weak var delegate: ScreenCaptureDelegate? {
        get { output.delegate }
        set { output.delegate = newValue }
    }
    
    init(screen: NSScreen, configuration: SCStreamConfiguration) async throws {
        guard let availableContent = try? await SCShareableContent.current else {
            throw Error.noPermission
        }
        
        guard let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
            throw Error.invalidScreen
        }
        
        guard let display = availableContent.displays.first(where: { $0.displayID == displayID }) else {
            throw Error.invalidScreen
        }
        
        let filter = SCContentFilter(display: display, excludingWindows: [])
        
        let output = Output()
        let stream = SCStream(filter: filter, configuration: configuration, delegate: output)
        
        do {
            videoQueue = DispatchQueue(label: "com.yc.ScreenCapture.videoQueue")
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: videoQueue)
        }
        catch {
            throw Error.failedToAdd(output: .screen)
        }
        
        if configuration.capturesAudio {
            do {
                audioQueue = DispatchQueue(label: "com.yc.ScreenCapture.audioQueue")
                try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: audioQueue)
            }
            catch {
                throw Error.failedToAdd(output: .audio)
            }
        }
        
        self.stream = stream
        self.output = output
    }
    
    /// This method may not be thread safe.
    func start() async throws {
        try await stream.startCapture()
    }
    
    /// This method may not be thread safe.
    func stop() async throws {
        try await stream.stopCapture()
        
        // After stream.stopCapture() finishes, it **should** be guaranteed that the Output objects delegate method should not be called again
        // Remember, the stream's didOutputSampleBuffer method is called from the video & audio queue's
        // So, we also want to wait for all of delegate methods to finish running, and of course they're on the video & audio queues
        // Because stream.stopCapture() doesn't wait for the audio & video queues to stop running (i.e. the Output object's delegate methods, it won't wait for them to return)
        
        if let videoQueue {
            await withCheckedContinuation { continuation in
                videoQueue.async {
                    continuation.resume()
                }
            }
        }
        
        if let audioQueue {
            await withCheckedContinuation { continuation in
                audioQueue.async {
                    continuation.resume()
                }
            }
        }        
    }
}
