//
//  openc2cApp.swift
//  openc2c
//
//  Created by BB on 3/12/23.
//

import SwiftUI

@main
struct openc2cApp: App {
    @StateObject private var serverViewModel = ServerViewModel()
    
    var body: some Scene {
        WindowGroup {
            ContentView(serverViewModel: serverViewModel)
        }
    }
}
