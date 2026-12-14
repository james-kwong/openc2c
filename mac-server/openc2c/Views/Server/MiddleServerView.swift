//
//  MiddleServerView.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation
import SwiftUI
import Combine
import AppKit

struct MiddleServerView: View {
    enum Mode: String, Hashable, RawRepresentable {
        case log, connectedHosts, preview
    }
    
    @AppStorage("MiddleServerView.mode") private var mode = Mode.log
    
    @ObservedObject var viewModel: ServerViewModel
    
    var body: some View {
        Group {
            switch mode {
            case .log:
                LogView(viewModel: viewModel)
            case .connectedHosts:
                ConnectedHostsView(viewModel: viewModel)
            case .preview:
                Text("Preview View (WIP). FPS: \(viewModel.fps)")
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Picker("View Mode", selection: $mode) {
                    Label("Log", systemImage: "chart.bar.doc.horizontal")
                        .tag(Mode.log)
                        .help("Log")
                    
                    Label("Connected Hosts", systemImage: "personalhotspot")
                        .tag(Mode.connectedHosts)
                        .help("Connected Hosts")
                    
                    Label("Preview", systemImage: "photo.tv")
                        .tag(Mode.preview)
                        .help("Preview")
                }
                .pickerStyle(.inline)
            }
        }
    }
}
