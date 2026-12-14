//
//  SidebarServerView.swift
//  openc2c
//
//  Created by BB on 3/13/23.
//

import SwiftUI
import ScreenCaptureKit

struct SidebarServerView: View {
    @SceneStorage("SidebarServerView.connectionExpanded") private var connectionExpanded = true
    @SceneStorage("SidebarServerView.captureExpanded") private var captureExpanded = true
    
    @SceneStorage("SidebarServerView.videoExpanded") private var videoExpanded = true
    @SceneStorage("SidebarServerView.audioExpanded") private var audioExpanded = true
    
    @ObservedObject var viewModel: ServerViewModel
    
    var body: some View {
        ScrollView {
            Form {
                VStack {
                    connectionView
                    
                    captureView
                }
            }
            .padding([.leading, .trailing])
        }
        
        .safeAreaInset(edge: .bottom, alignment: .leading, spacing: 0) {
            HStack {
                Button("Start") {
                    viewModel.start()
                }
                .disabled(!viewModel.startButtonEnabled)
                
                Button("Stop") {
                    viewModel.stop()
                }
                .disabled(!viewModel.stopButtonEnabled)
                
                Spacer()
            }
            .padding()
            .background(.black.opacity(0.05))
        }
        
        .navigationSplitViewColumnWidth(min: 250, ideal: 300)
        
        .alert(viewModel.alertData?.title ?? "Unable to fetch alert title", isPresented: $viewModel.showingAlert, presenting: viewModel.alertData, actions: { _ in
            Button("OK") { }
        }, message: { _, message in
            Text(message)
        })
    }
    
    @ViewBuilder
    private var connectionView: some View {
        HeaderView("Connection", isExpanded: $connectionExpanded) {
            VStack {
                TextField("Host:", text: $viewModel.connectionSettings.host)
                TextField("Port:", value: $viewModel.connectionSettings.port, format: .number.grouping(.never))
                
                TextField("# Threads:", value: $viewModel.connectionSettings.numberOfThreads, format: .number)
                TextField("Max Pending Connections:", value: $viewModel.connectionSettings.maximumPendingConnections, format: .number)
            }
            .padding(.bottom)
            .disabled(viewModel.connectionSettingsDisabled)
        }
    }
    
    @ViewBuilder
    private var captureView: some View {
        HeaderView("Capture", isExpanded: $captureExpanded) {
            VStack {
                Picker("Display", selection: $viewModel.selectedScreen) {
                    Text("None")
                        .tag(NSScreen?.none)
                    
                    Divider()
                    
                    ForEach(NSScreen.screens, id: \.self) { screen in
                        Text("\(screen.localizedName) (\(screen.pixelWidth) x \(screen.pixelHeight))")
                            .tag(NSScreen?.some(screen))
                    }
                }
                
                videoView
                
                audioView
            }
            .padding(.bottom)
            .disabled(viewModel.captureSettingsDisabled)
        }
    }
    
    @ViewBuilder private var videoView: some View {
        HeaderView("Video", isExpanded: $videoExpanded) {
            VStack {
                Group {
                    Toggle("Automatic Size", isOn: $viewModel.captureSettings.videoSettings.automaticSize)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    TextField("Width:", value: $viewModel.captureSettings.videoSettings.width, format: .number)
                        .disabled(viewModel.captureSettings.videoSettings.automaticSize)
                        .padding(.leading, 19.0)
                    
                    TextField("Height:", value: $viewModel.captureSettings.videoSettings.height, format: .number)
                        .disabled(viewModel.captureSettings.videoSettings.automaticSize)
                        .padding(.leading, 19.0)
                }
                
                TextField("Queue Depth:", value: $viewModel.captureSettings.videoSettings.queueDepth, format: .number)
                TextField("FPS:", value: $viewModel.captureSettings.videoSettings.fps, format: .number)
                
                Picker("Codec", selection: $viewModel.captureSettings.videoSettings.codec) {
                    ForEach(VideoCodec.allCases, id: \.self) { codec in
                        Text(codec.rawValue)
                    }
                }
                
                Toggle("Low Latency", isOn: $viewModel.captureSettings.videoSettings.lowLatency)
                    .disabled(!viewModel.videoLowLatencyAllowed)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 48)
                
                TextField("Average Bitrate:", value: $viewModel.captureSettings.videoSettings.averageBitrate, format: .number)
                
                Toggle("Automatic Max Frame Delay Count", isOn: $viewModel.captureSettings.videoSettings.automaticMaxFrameDelayCount)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                TextField("Max Frame Delay Count:", value: $viewModel.captureSettings.videoSettings.maxFrameDelayCount, format: .number)
                    .disabled(viewModel.captureSettings.videoSettings.automaticMaxFrameDelayCount)
                    .padding(.leading, 20)
                
                Toggle("Prioritize Speed", isOn: $viewModel.captureSettings.videoSettings.prioritizeSpeed)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.bottom)
        }
    }
    
    @ViewBuilder private var audioView: some View {
        HeaderView("Audio", isExpanded: $audioExpanded) {
            VStack {
                Toggle("Captures Audio", isOn: $viewModel.captureSettings.audioSettings.isEnabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                TextField("Sample Rate:", value: $viewModel.captureSettings.audioSettings.sampleRate, format: .number)
                    .disabled(!viewModel.captureSettings.audioSettings.isEnabled)
                    .padding(.leading, 19)
                
                TextField("Channel Count:", value: $viewModel.captureSettings.audioSettings.channelCount, format: .number)
                    .disabled(!viewModel.captureSettings.audioSettings.isEnabled)
                    .padding(.leading, 19)
            }
        }
    }
}
