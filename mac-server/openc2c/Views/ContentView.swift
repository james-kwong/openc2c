//
//  ContentView.swift
//  openc2c
//
//  Created by BB on 3/12/23.
//

import SwiftUI

struct ContentView: View {
    enum Mode: String, Hashable, RawRepresentable {
        case client, server
    }
    
    // TODO: Make this @SceneStorage if we ever get the client part potentially?
    
    // Try to guess the logic: Correct answer...
    // Because without the client view then we would always want to keep on the server view
    // With it however, then the user would have a more equal tendency to stay on the client or server view, so they wouldn't mind the client view being default
    @AppStorage("ContentView.mode") private var mode = Mode.server
    
    @ObservedObject var serverViewModel: ServerViewModel
    
    var body: some View {
        NavigationSplitView(sidebar: {
            Group {
                switch mode {
                case .client:
                    SidebarClientView()
                case .server:
                    SidebarServerView(viewModel: serverViewModel)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Spacer()
                    
                    Picker("View Mode", selection: $mode) {
                        Label("Client", systemImage: "desktopcomputer")
                            .tag(Mode.client)
                            .help("Client")
    
                        Label("Server", systemImage: "server.rack")
                            .tag(Mode.server)
                            .help("Server")
                    }
                    .pickerStyle(.inline)
                }
            }
        }, detail: {
            switch mode {
            case .client:
                MiddleClientView()
            case .server:
                MiddleServerView(viewModel: serverViewModel)
            }
        })
    }
}
