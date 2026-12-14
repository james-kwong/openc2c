//
//  ServerViewModel.swift
//  openc2c
//
//  Created by BB on 3/13/23.
//

import Foundation
import SwiftUI
import NIO
import ScreenCaptureKit
import Combine
import VideoToolbox

@MainActor
class ServerViewModel: ObservableObject {
    @AppStorage("ServerViewModel.connectionSettings") @CodableAdapter var connectionSettings = ConnectionSettings(
        host: "localhost",
        port: 9999,
        numberOfThreads: System.coreCount,
        maximumPendingConnections: 256
    )
    
    @AppStorage("ServerViewModel.captureSettings") @CodableAdapter var captureSettings = CaptureSettings(
        displayName: nil,
        videoSettings: VideoSettings(
            automaticSize: true,
            width: 0,
            height: 0,
            queueDepth: 5,
            fps: 60,
            codec: .h264,
            lowLatency: false, // TODO: Enable by default low-latency since its h264 by default
            averageBitrate: 3500000,
            automaticMaxFrameDelayCount: true,
            maxFrameDelayCount: kVTUnlimitedFrameDelayCount,
            prioritizeSpeed: true
        ),
        audioSettings: AudioSettings(
            isEnabled: false,
            sampleRate: 0,
            channelCount: 0
        )
    )
    
    @Published var selectedScreen: NSScreen?
    
    @Published var startButtonEnabled = true
    @Published var stopButtonEnabled = false
    
    @Published var showingAlert = false
    @Published var alertData: (title: String, message: String)?
    
    // Low-Latency mode is only available for h264
    var videoLowLatencyAllowed: Bool {
        captureSettings.videoSettings.codec == .h264
    }
    
    var connectionSettingsDisabled: Bool {
        !startButtonEnabled
    }
    
    var captureSettingsDisabled: Bool {
        !startButtonEnabled
    }
    
    private var cancellables = Set<AnyCancellable>()
    
    private let logger: ObservableLogger
    private let c2cHandler: C2CHandler
    
    var logMessages: [ObservableLogger.Message] {
        logger.messages
    }
    
    var connectedHosts: [C2CHandler.ConnectedHost] {
        c2cHandler.connectedHosts.elements
    }
    
    var fps: Double {
        c2cHandler.frameCounter.fps
    }
    
    init() {
        logger = ObservableLogger()
        c2cHandler = C2CHandler(logger: logger)
        
        // TODO: Test if this works by hooking it up to monitor and seeing it appear.
        
        // Notifiy whenever # of screen changes & refresh our view
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification, object: NSApplication.shared).sink { [weak self] _ in
            self?.objectWillChange.send()
        }.store(in: &cancellables)
        
        // If user has previously saved a displayName
        // However we don't sink this because it's hard and weird,
        // And nobody is directly changing captureSettings.displayName unless it's an update from selectedScreen
        if let selectedScreenName = captureSettings.displayName {
            selectedScreen = NSScreen.screens.single(where: { $0.localizedName == selectedScreenName })
        }
        
        $selectedScreen.sink { [weak self] newValue in
            guard let self else {
                return
            }
            
            let name = newValue?.localizedName
            
            guard name != self.captureSettings.displayName else {
                return
            }
            
            self.captureSettings.displayName = name
        }.store(in: &cancellables)
        
        logger.objectWillChange.sink { [weak self] in
            self?.objectWillChange.send()
        }.store(in: &cancellables)
        
        c2cHandler.objectWillChange.sink { [weak self] in
            self?.objectWillChange.send()
        }.store(in: &cancellables)
    }
    
    deinit {
        print("ServerViewModel.deinit")
    }
    
    func start() {
        precondition(startButtonEnabled && !stopButtonEnabled)
        
        let connectionSettings = self.connectionSettings
        let captureSettings = self.captureSettings
        
        guard let screen = selectedScreen else {
            alertData = (title: "No Selected Screen", message: "Please select a screen from the available options.")
            showingAlert = true
            return
        }
        
        guard captureSettings.videoSettings.queueDepth >= 3, captureSettings.videoSettings.queueDepth <= 16 else {
            alertData = (title: "Invalid Queue Depth", message: "The queue depth must be between 3 and 16, inclusive.")
            showingAlert = true
            return
        }
        
        guard captureSettings.videoSettings.fps > 0 else {
            alertData = (title: "Invalid FPS", message: "The FPS must be greater than 0.")
            showingAlert = true
            return
        }
        
        startButtonEnabled = false
        
        Task { [screen, connectionSettings, captureSettings] in
            do {
                try await c2cHandler.start(screen: screen, connectionSettings: connectionSettings, captureSettings: captureSettings)
                stopButtonEnabled = true
            }
            catch let error {
                logger.error("Failed to start OpenC2C: \(error.localizedDescription)")
                
                alertData = (title: "Error Starting OpenC2C", message: error.localizedDescription)
                showingAlert = true
                
                startButtonEnabled = true
            }
        }
    }
    
    func stop() {
        stopButtonEnabled = false
        
        Task {
            do {
                try await c2cHandler.stop()
                
                startButtonEnabled = true
            }
            catch let error {
                logger.error("Failed to stop OpenC2C: \(error.localizedDescription)")
                
                alertData = (title: "Error Stopping OpenC2C", message: error.localizedDescription)
                showingAlert = true
                
                stopButtonEnabled = true
            }
        }
    }
    
    func downloadLog() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.log, .utf8PlainText]
        panel.canCreateDirectories = true
        panel.canSelectHiddenExtension = true
        panel.isExtensionHidden = false
        
        if panel.runModal() == .OK, let url = panel.url {
            let text = logger.renderText()
            
            do {
                try text.write(to: url, atomically: false, encoding: .utf8)
            }
            catch let error {
                alertData = (title: "Error Saving Log", message: error.localizedDescription)
                showingAlert = true
            }
        }
    }
}
