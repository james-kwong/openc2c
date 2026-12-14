//
//  SidebarServerView+HeaderView.swift
//  openc2c
//
//  Created by BB on 6/13/23.
//

import Foundation
import SwiftUI

extension SidebarServerView {
    struct HeaderView<Content: View>: View {
        let title: String
        @Binding var isExpanded: Bool
        @ViewBuilder let content: () -> Content
        
        init(_ title: String, isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) {
            self.title = title
            _isExpanded = isExpanded
            self.content = content
        }
        
        var body: some View {
            VStack(alignment: .leading) {
                HStack {
                    Button(action: {
                        withAnimation {
                            isExpanded.toggle()
                        }
                    }) {
                        Image(systemName: "chevron.right")
                            .rotationEffect(Angle(degrees: isExpanded ? 90 : 0))
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.borderless)
                    
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation {
                        isExpanded.toggle()
                    }
                }
                
                VStack {
                    if isExpanded {
                        content()
                            .padding(.leading, 10.0)
                            .transition(.move(edge: .top))
                    }
                    else {
                        Color.clear
                            .frame(height: 0)
                    }
                }
                .clipped()
            }
        }
    }
}
