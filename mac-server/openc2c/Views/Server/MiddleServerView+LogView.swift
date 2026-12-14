//
//  MiddleServerView+LogView.swift
//  openc2c
//
//  Created by BB on 6/19/23.
//

import Foundation
import SwiftUI

extension MiddleServerView {
    struct LogView: View {
        @Environment(\.colorScheme) private var colorScheme
        
        @ObservedObject var viewModel: ServerViewModel
        
        var body: some View {
            Group {
                if viewModel.logMessages.isEmpty {
                    Text("No Log Messages")
                        .emptyPanel()
                }
                else {
                    Table(viewModel.logMessages) {
                        TableColumn("Date") { message in
                            Text(message.formattedDate)
                                .foregroundColor(color(for: message.level))
                        }
                        
                        TableColumn("Severity") { message in
                            Text(message.formattedLevel)
                                .foregroundColor(color(for: message.level))
                        }
                        
                        TableColumn("Message") { message in
                            // Enable multi-lined messages
                            
                            Text(message.message)
                                .foregroundColor(color(for: message.level))
                                .lineLimit(nil)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .textSelection(.enabled)
                    .fontDesign(.monospaced)
                }
            }
            .frame(minWidth: 225, maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: {
                        viewModel.downloadLog()
                    }) {
                        Label("Download Log", systemImage: "square.and.arrow.down.fill")
                    }
                    .help("Download Log")
                    .padding(.trailing, 10)
                    .disabled(viewModel.logMessages.isEmpty)
                }
            }
            .navigationTitle("Log")
            .navigationSubtitle("\(viewModel.logMessages.count) messages")
        }
        
        private func color(for level: ObservableLogger.Level) -> Color {
            switch level {
            case .info:
                return .primary
            case .warning:
                // .yellow is too bright for light mode
                return .yellow
                    .adjust(brightness: colorScheme == .dark ? 0.0 : -0.05)
            case .error:
                return .red
            }
        }
    }
}
