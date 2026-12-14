////
////  MiddleServerView+DetailsView.swift
////  openc2c
////
////  Created by BB on 6/15/23.
////
//
//import Foundation
//import SwiftUI
//
//extension MiddleServerView {
//    struct DetailsView: View {
//        enum Mode: String, Hashable, RawRepresentable {
//            case log, connectedHosts
//        }
//
//        @AppStorage("MiddleServerView.DetailsView.mode") private var mode = Mode.log
//
//        @ObservedObject var viewModel: ServerViewModel
//
//        var body: some View {
//            switch mode {
////            case .log:
////                logView
//            case .connectedHosts:
//                connectedHostsView
//            default:
//                fatalError()
//            }
//        }
//
////        @ViewBuilder
////        private var logView: some View {
//
//
////            .padding(.bottom)
////            .safeAreaInset(edge: .bottom, alignment: .leading, spacing: 0) {
////                HStack {
////                    Text("FPS: 60")
////
////                    Spacer()
////
////                    Button(action: {
////
////                    }, label: {
////                        Image(systemName: "square.and.arrow.down.fill")
////                            .resizable()
////                            .aspectRatio(contentMode: .fit)
////                            .frame(width: 20, height: 20)
////                    })
////                    .buttonStyle(.borderless)
////                    .help("Download Log")
////
//////                    Spacer()
////
//////                    modeSwitcherView
////                }
////                .padding([.leading, .trailing, .bottom])
////            }
////        }
//
//        @ViewBuilder
//        private var connectedHostsView: some View {
//            VStack {
//                if false {
//                    Text("No Connected Hosts")
//
//                }
//                else {
////                    Table(viewModel.c2cHandler.connectedHosts) {
////                        TableColumn("Address", value: \.address)
////                        TableColumn("Identifier", value: \.identifierString)
////                    }
//                }
//            }
//            .frame(minWidth: 225, maxWidth: .infinity, maxHeight: .infinity)
//
////            .padding(.bottom)
////            .safeAreaInset(edge: .bottom, alignment: .leading, spacing: 0) {
////                HStack {
////                    Text("5 connected hosts")
////                        .frame(height: 20)
////
////                    Spacer()
////
//////                    modeSwitcherView
////                }
////                .padding([.leading, .trailing, .bottom])
////            }
//        }
//    }
//}
