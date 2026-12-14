//
//  ObservableLogger.swift
//  openc2c
//
//  Created by BB on 6/15/23.
//

import Foundation

class ObservableLogger: ObservableObject {
    enum Level: String, Hashable, Codable {
        case info, warning, error
    }
    
    struct Message: Identifiable {
        private static let dateFormatStyle = Date.FormatStyle.dateTime
            .month(.abbreviated) // Jun
            .day(.defaultDigits) // 1, or 19
            .year(.padded(4)) // 2023
            .hour(.defaultDigits(amPM: .abbreviated)) // 8 PM, or 11 AM
            .minute(.twoDigits) // 08
            .second(.twoDigits) // 07
            .secondFraction(.fractional(2)) // .59, so 2 digits for the fractional part of the second
            .timeZone(.specificName(.short)) // PDT
        
        let id = UUID()
        
        let date: Date
        let level: Level
        let message: String
        
        var formattedDate: String {
            date.formatted(Self.dateFormatStyle)
        }
        
        var formattedLevel: String {
            level.rawValue
        }
    }
    
    @Published private(set) var messages: [Message]
    
    init() {
        messages = [Message]()
    }
    
    /// This function may be called on any thread.
    func log(level: Level, _ message: String) {
        // Get the date first so it's a more accurate representation of when this message was logged
        let date = Date()
        
        DispatchQueue.main.async {
            let message = Message(
                date: date,
                level: level,
                message: message
            )
            
            self.messages.append(message)
        }
    }
    
    /// This function may be called on any thread.
    func info(_ message: String) {
        log(level: .info, message)
    }
    
    /// This function may be called on any thread.
    func warning(_ message: String) {
        log(level: .warning, message)
    }
    
    /// This function may be called on any thread.
    func error(_ message: String) {
        log(level: .error, message)
    }
    
    /// This function may only be called on the main thread (DispatchQueue.main)
    func renderText() -> String {
        messages
            .lazy.map { "[\($0.formattedDate), \($0.formattedLevel.uppercased())]: \($0.message)" }
            .joined(separator: "\n")
    }
}
