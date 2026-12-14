//
//  ServerViewModel+C2CHandler.swift
//  openc2c
//
//  Created by BB on 6/17/23.
//

import Foundation
import NIO
import CoreMedia
import ScreenCaptureKit
import OrderedCollections
import AppKit
import Combine

extension ServerViewModel {
    @MainActor
    class C2CHandler: ObservableObject {
        @Published var connectedHosts = OrderedSet<ConnectedHost>()
        let logger: ObservableLogger
        let frameCounter: FrameCounter
        
        private var cancellables = Set<AnyCancellable>()
        
        private var server: C2CServer?
        private var capture: ScreenCapture?
        private var compressor: VideoCompressor?
        private var inputHandler: InputHandler?
        
        private var isCaptureStarted = false
        private var compressedFrameBuffer: ByteBuffer
        
        init(logger: ObservableLogger) {
            self.logger = logger
            
            frameCounter = FrameCounter()
            
            // Allocate an 8MB buffer for the frames initially
            compressedFrameBuffer = ByteBufferAllocator().buffer(capacity: 1024 * 1024 * 8)
            
            frameCounter.objectWillChange.sink { [weak self] in
                self?.objectWillChange.send()
            }.store(in: &cancellables)
        }
        
        func start(screen: NSScreen, connectionSettings: ConnectionSettings, captureSettings: CaptureSettings) async throws {
            precondition(server == nil && capture == nil && compressor == nil && inputHandler == nil)
            
            // MARK: Creating Screen Capture
            
            let streamConfiguration = SCStreamConfiguration()
            
            if captureSettings.videoSettings.automaticSize {
                streamConfiguration.width = screen.pixelWidth
                streamConfiguration.height = screen.pixelHeight
                
                logger.info("Automatic size for capture requested; using dimensions of \(streamConfiguration.width) x \(streamConfiguration.height)")
            }
            else {
                streamConfiguration.width = captureSettings.videoSettings.width
                streamConfiguration.height = captureSettings.videoSettings.height
            }
            
            streamConfiguration.scalesToFit = true
            streamConfiguration.showsCursor = true
            
            streamConfiguration.queueDepth = captureSettings.videoSettings.queueDepth
            
            // TODO: Potentially document setting zero, or adding a maximum frame rate option,
            // Because passing in zero for this sets maximum possible FPS
            streamConfiguration.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(captureSettings.videoSettings.fps))
            
            streamConfiguration.capturesAudio = captureSettings.audioSettings.isEnabled
            
            if captureSettings.audioSettings.isEnabled {
                streamConfiguration.sampleRate = captureSettings.audioSettings.sampleRate
                streamConfiguration.channelCount = captureSettings.audioSettings.channelCount
                streamConfiguration.excludesCurrentProcessAudio = true
            }
            
            let capture = try await ScreenCapture(screen: screen, configuration: streamConfiguration)
            capture.delegate = self
            
            // MARK: Creating Video Compressor
            
            let lowLatency = (captureSettings.videoSettings.codec == .h264) && captureSettings.videoSettings.lowLatency
            if captureSettings.videoSettings.lowLatency && (captureSettings.videoSettings.codec != .h264) {
                logger.warning("Low Latency mode can only be enabled for the h264 codec. The current codec is \(captureSettings.videoSettings.codec.rawValue); disabling Low Latency mode")
            }
            
            let maxFrameDelayCount: Int
            if captureSettings.videoSettings.automaticMaxFrameDelayCount {
                maxFrameDelayCount = VideoCompressor.defaultMaxFrameDelayCount
                logger.info("Automatic max frame delay count requested; using value of \(maxFrameDelayCount)")
            }
            else {
                maxFrameDelayCount = captureSettings.videoSettings.maxFrameDelayCount
            }
            
            // TODO: Investigate why low latency doesnt send any frames.
            let compressor = try VideoCompressor(
                width: streamConfiguration.width,
                height: streamConfiguration.height,
                codec: captureSettings.videoSettings.codec,
                encoderSpecification: VideoCompressor.standardEncoderSpecification(
                    lowLatency: lowLatency
                ),
                sessionProperties: VideoCompressor.standardSessionProperties(
                    frameReordering: false,
                    averageBitRate: captureSettings.videoSettings.averageBitrate,
                    profileLevel: captureSettings.videoSettings.codec.standardProfileLevel,
                    maxFrameDelayCount: maxFrameDelayCount,
                    realTime: true,
                    frameRate: captureSettings.videoSettings.fps,
                    prioritizeSpeed: captureSettings.videoSettings.prioritizeSpeed
                )
            )
            compressor.delegate = self
            
            // We should always be able to encode the captureSettings; if this fails, something is seriously wrong
            let captureSettingsDescription: String = try JSONEncoder.encode(captureSettings, outputFormatting: .prettyPrinted)
            logger.info("Prepared screen capture device & encoder with configuration: \(captureSettingsDescription)")
            
            let server = C2CServer(
                numberOfThreads: connectionSettings.numberOfThreads,
                maximumPendingConnections: Int32(connectionSettings.maximumPendingConnections)
            )
            server.delegate = self
            
            let inputHandler = try InputHandler(logger: logger, screen: screen, outputWidth: compressor.width, outputHeight: compressor.height)
            
            self.server = server
            self.capture = capture
            self.compressor = compressor
            self.inputHandler = inputHandler
            
            frameCounter.start()
            
            // TODO: This doesn't handle this correctly.
            do {
                let address = try await server.bind(host: connectionSettings.host, port: connectionSettings.port)
                
                let connectionSettingsDescription: String = try JSONEncoder.encode(connectionSettings, outputFormatting: .prettyPrinted)
                logger.info("Started server & listening on \(address!.description)\nConnection settings: \(connectionSettingsDescription)")
            }
            catch let error {
                frameCounter.stop()
                
                self.server = nil
                self.capture = nil
                self.compressor = nil
                self.inputHandler = nil
                
                throw error
            }
        }
        
        func stop() async throws {
            guard let server, let capture, let compressor, let inputHandler else {
                // TODO: CHECK
                preconditionFailure()
            }
            
            // TODO: HANDLEN THIS METHOD THROWING, WE ACTUALLY WANT TO ALLOW NILLABLES!!!
            
            // Wait for the capture to stop first, because I'm afraid deallocating SCStream might not wait for all the called delegate methods to finish first
            // So we try await for the capture to finish stopping, which should theoretically mean all the delegate methods have returned first
            // This is important because our ScreenCapture delegate methods use the compressor property, which we're nilling out here
            
            // After the server is shutdown, no more events from C2CServer will occur (tested)
            // TODO: CLEAR OUT ALL NIO CHANNELS SO THAT WRITEANDFLUSH IS OK
            try await server.shutdown()
            
            if isCaptureStarted {
                try await capture.stop()
                isCaptureStarted = false
            }
            
            compressor.shutdown()
            
            self.inputHandler = nil
            
            frameCounter.stop()
            
            self.compressor = nil
            
            self.capture = nil
            
            self.server = nil
            
            logger.info("Stopped OpenC2C successfully")
        }
    }
}

extension ServerViewModel.C2CHandler : C2CServerDelegate {
    func clientConnected(_ client: Channel) {
//        print("Sleep")
//        sleep(10)
//        print("Finished sleeping")
        guard let compressor, let capture else {
            preconditionFailure("compressor or capture was unexpectedly nil in clientConnected")
        }
        
        let connectedHost = ConnectedHost(channel: client)
        
        let initializationPacket = C2CInitializationConfigPacket(
            codec: C2CCodec(videoCodec: compressor.codec),
            width: Int32(compressor.width),
            height: Int32(compressor.height)
        )
        
        let initializationPacketDescription = (try? JSONEncoder.encode(initializationPacket, outputFormatting: .prettyPrinted)) ?? "[UNKNOWN PACKET DESCRIPTION]"
        logger.info("Client connected (Address: \(connectedHost.address) Identifier: \(connectedHost.identifierString)); initiating handshake with packet: \(initializationPacketDescription)")
        
        let header = C2CPacketHeader(type: .InitialConfig, length: UInt64(C2CInitializationConfigPacket.writtenSize))
        var buffer = client.allocator.buffer(capacity: MemoryLayout<UInt64>.size + Int(header.length))
        
        // Write the header
        buffer.writeInteger(header.value, endianness: .big, as: UInt64.self)
        
        // Write the packet data
        _ = initializationPacket.write(to: &buffer)
        
        client.writeAndFlush(buffer, promise: nil)
        
        // Now we update any connected hosts
        // If we look at SwiftNIO chat server, they also rely on channelActive and channelInactive being called on the same thread (or at least synchronized) for the same channel, or else their logic could fail
        // We also confirmed this via experiments (sleep(10) in clientConnected, the disconnect only happens after the sleep)
        // That's because we're worried about clientDisconnected logic of removing channel being called before clientConnected logic
        // That's why we block for the Task to finish first; or else clientDisconnected's Task could run first
        
        let semaphore = DispatchSemaphore(value: 0)
        Task { @MainActor in
            let inserted = self.connectedHosts.append(connectedHost).inserted
            precondition(inserted, "There was a duplicated connected host (ID-wise)")
            
            if !isCaptureStarted {
                // Start it beforehand for safety; once we try await, this task is suspended
                // And so maybe? it's possible for start() to directly call screenCaptureDidStopWithError who is immediately
                // Able to launch back onto the main queue and execute code on main thread because our current task here is suspended
                // And that sets isCaptureStarted to false, so if we assign it to true only after the call to start(),
                // Then it could overwrite the screenCaptureDidStopWithError's write
                isCaptureStarted = true
                
                // because if the conmputer is fully sleeps
                MacPowerManagement.wakeFromSleep()
                
                do {
                    logger.info("Client connected and screen capture isn't started; attempting to start now...")
                    
                    try await capture.start()
                    
                    logger.info("Successfully started screen capture")
                }
                catch let error {
                    isCaptureStarted = false
                    logger.error("Failed to start screen capture: \(error.localizedDescription)")
                }
            }
            
            semaphore.signal()
        }
        
        semaphore.wait()
    }
    
    func clientDisconnected(_ client: Channel) {
        guard let capture else {
            preconditionFailure("capture was unexpectedly nil in clientDisconnected")
        }
        
        let connectedHost = ConnectedHost(channel: client)
        
        logger.info("Client disconnected (Address: \(connectedHost.address) Identifier: \(connectedHost.identifierString))")
        
        let semaphore = DispatchSemaphore(value: 0)
        Task { @MainActor in
            let removed = self.connectedHosts.remove(connectedHost)
            precondition(removed != nil, "A client disconnected, but could not find that they had ever connected (ID-wise)")
            
            // Sometimes isCaptureStarted could still be false because capture.start could have failed
            if self.connectedHosts.isEmpty && isCaptureStarted {
                do {
                    logger.info("Client has disconnected and there are no more connections left; attempting to stop now...")
                    
                    try await capture.stop()
                    
                    // We can assign false after the fact, because if screenCaptureDidStopWithError is called after we call stop(),
                    // It just merely reassigns false, so different logic than clientConnected
                    
                    // And there shouldn't be any race condition: Say, in this function ATM, clientConnected called again (although no possible?). It's waiting for this to finish. Then capture.stop(), a queue launch and it asks to say isCaptureStarted = false.
                    // The clientConnected one executes first. It starts it, and isCaptureStarted = true. But then it disables again :(
                    // The reason this occurs is because normally, if the stream delegate queue launch executes after the fact, then isCaptureStarted is still true in clientConnected, so nothing happens. But here we change that.
                    // TODO: Fix this
                    isCaptureStarted = false
                    
                    logger.info("Successfully stopped screen capture")
                }
                catch let error {
                    logger.error("Failed to stop screen capture: \(error.localizedDescription)")
                }
            }
            
            semaphore.signal()
        }
        
        semaphore.wait()
    }
    
    func readPacket(_ packet: C2CPacket) {
        guard let inputHandler else {
            preconditionFailure("inputHandler was unexpectedly nil in readPacket")
        }
        
        inputHandler.processPacket(packet)
    }
}

extension ServerViewModel.C2CHandler: ScreenCaptureDelegate {
    func screenCaptureDidOutputSampleBuffer(_ sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard sampleBuffer.isValid else {
            return
        }
        
        switch type {
        case .screen:
            processVideoBuffer(sampleBuffer)
        case .audio:
            break
        @unknown default:
            break
        }
    }
    
    func screenCaptureDidStopWithError(_ error: Error) {
        // This is protected from race conditions, because if this queue block and clientConnected race:
        
        // Then let's say, this queue block gets delayed, then isCaptureStarted = true, and in clientConnected nothing happens
        // This is good because technically, the screen capture hasn't "fully stopped" yet according to clientConnected, and so we shouldn't try starting screen capture again
        
        // Let's say, this queue block gets executed first, then isCaptureStarted = false, and by the time the block executes, it's guaranteed that the screen capture has stopped (**did**StopWithError).
        // With this, we are making the assumption that even if we're still in this block (say a sleep(1000) at the end of this function), it's OK to call capture.start() because the capture has already stopped.
        DispatchQueue.main.async {
            self.isCaptureStarted = false
            self.logger.error("Screen capture unexpectedly stopped: \(error.localizedDescription)")
        }
    }
    
    // Reference: https://developer.apple.com/documentation/screencapturekit/capturing_screen_content_in_macos
    private func processVideoBuffer(_ sampleBuffer: CMSampleBuffer) {
        guard let compressor else {
            preconditionFailure("compressor was unexpectedly nil in processVideoBuffer")
        }
        
        // Get an array of sample attachments (array of dictionary)
        guard let attachmentsArray = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]] else {
            return
        }
        
        // There should only be 1 sample attachment array
        guard let attachments = attachmentsArray.single else {
            return
        }
        
        guard let statusRawValue = attachments[.status] as? Int,
              let status = SCFrameStatus(rawValue: statusRawValue) else {
            return
        }
        
        // Ignore incomplete frames;
        // So idle frames, or when the capture is stopped, etc.
        guard status == .complete else {
            return
        }
        
        do {
            try compressor.encode(sampleBuffer: sampleBuffer, forceKeyFrame: false)
        }
        catch let error {
            logger.error("Failed to encode frame for compression: \(error.localizedDescription)")
        }
    }
}

extension ServerViewModel.C2CHandler: VideoCompressorDelegate {
    func videoCompressorDidOutputSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        guard let server, let compressor else {
            preconditionFailure("server or compressor was unexpectedly nil in videoCompressorDidOutputSampleBuffer")
        }
        
        guard sampleBuffer.isValid else {
            return
        }
        
        // We're re-writing the frame buffer
        compressedFrameBuffer.moveWriterIndex(to: 0)
        
        // Write the initial packet header
        compressedFrameBuffer.writeInteger(0, endianness: .big, as: UInt64.self)
        
        do {
            let numberWritten = try sampleBuffer.write(to: &compressedFrameBuffer, videoCodec: compressor.codec)
            
            let header = C2CPacketHeader(type: .VideoFrame, length: UInt64(numberWritten))
            
            compressedFrameBuffer.setInteger(header.value, at: 0, endianness: .big, as: UInt64.self)
            
            // The reader index is still at zero
            server.writeAndFlush(packet: C2CPacket(header: header, combinedData: compressedFrameBuffer))
            
            // We've successfully written the frame out to the network
            frameCounter.addFrame()
        }
        catch let error {
            logger.error("Failed to serialize compressed frame for the network: \(error.localizedDescription)")
        }
    }
}
