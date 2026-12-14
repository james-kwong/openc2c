//
//  MiddleServerView+ConnectedHostsView.swift
//  openc2c
//
//  Created by BB on 6/19/23.
//

import Foundation
import SwiftUI

extension MiddleServerView {
    struct ConnectedHostsView: View {
        @ObservedObject var viewModel: ServerViewModel
        
        var body: some View {
            Group {
                if viewModel.connectedHosts.isEmpty {
                    Text("No Connected Hosts")
                        .emptyPanel()
                }
                else {
                    Table(viewModel.connectedHosts) {
                        TableColumn("Address", value: \.address)
                        TableColumn("Identifier", value: \.identifierString)
                    }
                    .textSelection(.enabled)
                }
            }
            .frame(minWidth: 225, maxWidth: .infinity, maxHeight: .infinity)
            
            .navigationTitle("Connected Hosts")
            .navigationSubtitle("\(viewModel.connectedHosts.count) connected hosts")
        }
    }
}
