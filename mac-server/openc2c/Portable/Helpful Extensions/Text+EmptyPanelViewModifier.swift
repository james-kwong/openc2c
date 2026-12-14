//
//  Text+EmptyPanelViewModifier.swift
//  openc2c
//
//  Created by BB on 6/20/23.
//

import Foundation
import SwiftUI

struct EmptyPanelViewModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.title)
            .foregroundColor(.secondary)
            .opacity(0.75)
    }
}

extension Text {
    func emptyPanel() -> some View {
        self
            .modifier(EmptyPanelViewModifier())
    }
}
