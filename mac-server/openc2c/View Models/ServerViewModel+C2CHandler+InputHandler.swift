//
//  ServerViewModel+C2CHandler+InputHandler.swift
//  openc2c
//
//  Created by BB on 6/20/23.
//

import Foundation
import CoreGraphics
import NIO
import AppKit

extension ServerViewModel.C2CHandler {
    class InputHandler {
        enum InitError: Error {
            case unableToCreateEventSource
        }
        
        /// All access to this must be on the main queue.
        private let source: CGEventSource
        
        private let logger: ObservableLogger
        private let screen: NSScreen
        
        private let outputWidth: Int
        private let outputHeight: Int
        
        private var temporalState: TemporalState
        
        init(logger: ObservableLogger, screen: NSScreen, outputWidth: Int, outputHeight: Int) throws {
            guard let source = CGEventSource(stateID: .privateState) else {
                throw InitError.unableToCreateEventSource
            }
            
            self.source = source
            
            self.logger = logger
            self.screen = screen
            
            self.outputWidth = outputWidth
            self.outputHeight = outputHeight
            
            self.temporalState = TemporalState()
        }
        
        func processPacket(_ packet: C2CPacket) {
            let header = packet.header
            let data = packet.data
            
            switch header.type {
            case .KeyDown, .KeyUp:
                keyDownUp(header: header, data: data)
            case .MouseMoved, .MouseScroll:
                mouseMovedScroll(header: header, data: data)
            case .MouseDown, .MouseUp:
                mouseDownUp(header: header, data: data)
            default:
                logger.warning("Input packet (header: \(Self.headerDescription(header))) from client is invalid: Invalid packet type for input")
                break
            }
        }
        
        private func keyDownUp(header: C2CPacketHeader, data: ByteBuffer) {
            var data = data
            
            func headerDescription() -> String {
                return Self.headerDescription(header)
            }
            
            precondition(header.type == .KeyDown || header.type == .KeyUp, "keyDownUp's header parameter (\(headerDescription())) is invalid")
            
            guard let keyRaw = data.readInteger(endianness: .big, as: Int32.self) else {
                logger.warning("Key packet (header: \(headerDescription())) was invalid: Not enough bytes for key data")
                return
            }
            
            guard let key = C2CKeyboardIndependentKey(rawValue: keyRaw) else {
                logger.warning("Key packet (header: \(headerDescription())) was invalid: key data (\(keyRaw)) was not one of the available choices")
                return
            }
            
            guard let keyNameLength = data.readInteger(endianness: .big, as: UInt8.self) else {
                logger.warning("Key packet (header: \(headerDescription())) was invalid: Not enough bytes for the length code")
                return
            }
            
            let keyCode: KeyCode
            
            // (KeyNameExists, KeyExists)
            switch (keyNameLength > 0, key != .Invalid) {
            case (true, true):
                logger.warning("Key packet (header: \(headerDescription())) was invalid: The key name length (\(keyNameLength)) was greater than zero, but the provided key was not .Invalid, as required with this configuration")
                return
            case (false, false):
                logger.warning("Key packet (header: \(headerDescription())) was invalid: The key name length (\(keyNameLength)) is <= 0 but the provided key is .Invalid, which is not allowed with this configuration")
                return
            case (true, false):
                // Key is invalid here, and there's just a key name
                
                guard let keyName = data.readString(length: Int(keyNameLength)) else {
                    logger.warning("Key packet (header: \(headerDescription())) was invalid: Unable to read \(keyNameLength) bytes of UTF-8 key-name data as specified")
                    return
                }
                
                keyCode = .dependent(DependentKeyCode(value: keyName))
            case (false, true):
                // There's no key name here, but there's an independent key
                
                guard let localKey = key.keyCode else {
                    logger.warning("Key packet (header: \(headerDescription())) was unaccepted: The key (\(key)) does not have a corresponding layout-independent system-key match")
                    return
                }
                
                keyCode = .independent(localKey)
            }
            
            DispatchQueue.main.async { [self, keyCode, header] in
                // We need to access KeyCodeConverter on the main thread only as required (see comments in KeyCodeConverter.swift)
                guard let cgKeyCode = KeyCodeConverter.shared.cgKeyCode(for: keyCode) else {
                    let keyCodeDescription: String
                    switch keyCode {
                    case .dependent(let dependentKeyCode):
                        keyCodeDescription = "Layout-Dependent[\(dependentKeyCode.value)]"
                    case .independent(let independentKeyCode):
                        keyCodeDescription = "Layout-Independent[\(independentKeyCode)]"
                    }
                    
                    logger.warning("Key packet (header: \(Self.headerDescription(header))) was unaccepted: The key (\(keyCodeDescription)) does not have a corresponding system-key match")
                    return
                }
                
                // We already preconditioned above that header is either KeyDown or KeyUp
                guard let event = CGEvent(keyboardEventSource: self.source, virtualKey: cgKeyCode, keyDown: header.type == .KeyDown) else {
                    logger.warning("Unable to create CGEvent for the key code (\(cgKeyCode)). Packet Header: \(Self.headerDescription(header))")
                    return
                }
                
                // Remove the function key, because some key combinations (say, Command Right Arrow) cause the FN key modifier to be implicitly added
                // This is also the reason why we don't need to explicitly state the .command or .shift modifier flags, because the CGEventSource (or system) automatically adds them when it detects Shift or Command is pressed
                // Likewise, it appears the FN key is automatically added, but unfortunately, it for some reason is never removed once the FN flag is added for the first time
                // This results in things like the Emoji or Dictation window popping up (as if the Globe key (fn) were held down)
                event.flags.remove(.maskSecondaryFn)
                
                event.post(tap: .cgSessionEventTap)
            }
        }
        
        private func mouseMovedScroll(header: C2CPacketHeader, data: ByteBuffer) {
            var data = data
            
            func headerDescription() -> String {
                return Self.headerDescription(header)
            }
            
            precondition(header.type == .MouseMoved || header.type == .MouseScroll, "mouseMovedScroll's header parameter (\(headerDescription())) is invalid")
            
            guard let (x, y) = readXY(from: &data, headerDescription: headerDescription) else {
                // We don't log because readXY handles that
                return
            }
            
            DispatchQueue.main.async { [self, x, y, header] in
                let (x, y) = scaleXY(x: x, y: y)
                
                let event: CGEvent?
                
                switch header.type {
                case .MouseMoved:
                    let position = CGPoint(x: x, y: y)
                    
                    // mouseButton: "This parameter is ignored unless the mouseType parameter is kCGEventOtherMouseDown, kCGEventOtherMouseDragged, or kCGEventOtherMouseUp"
                    event = CGEvent(mouseEventSource: self.source, mouseType: .mouseMoved, mouseCursorPosition: position, mouseButton: .left)
                case .MouseScroll:
                    guard let xI = Int32(exactly: x.rounded()) else {
                        logger.warning("Mouse scroll packet (header: \(Self.headerDescription(header))) was unacceptable: x-delta value is unrepresentable")
                        return
                    }
                    
                    guard let yI = Int32(exactly: y.rounded()) else {
                        logger.warning("Mouse scroll packet (header: \(Self.headerDescription(header))) was unacceptable: y-delta value is unrepresentable")
                        return
                    }
                    
                    event = CGEvent(scrollWheelEvent2Source: self.source, units: .line, wheelCount: 2, wheel1: yI, wheel2: xI, wheel3: 0)
                default:
                    preconditionFailure("mouseMovedScroll's header parameter is illegal")
                }
                
                guard let event else {
                    logger.warning("Unable to create CGEvent for the mouse event at position (x: \(x), y: \(y)). Packet Header: \(Self.headerDescription(header))")
                    return
                }
                
                temporalState.operate(on: event)
                
                event.post(tap: .cgSessionEventTap)
            }
        }
        
        private func mouseDownUp(header: C2CPacketHeader, data: ByteBuffer) {
            var data = data
            
            func headerDescription() -> String {
                return Self.headerDescription(header)
            }
            
            precondition(header.type == .MouseDown || header.type == .MouseUp, "mouseDownUp's header parameter (\(headerDescription())) is invalid")
            
            guard let (x, y) = readXY(from: &data, headerDescription: headerDescription) else {
                // We don't log because readXY handles that
                return
            }
            
            guard let mouseButtonRaw = data.readInteger(endianness: .big, as: UInt8.self) else {
                logger.warning("Mouse packet (header: \(headerDescription())) was invalid: Not enough bytes for mouse button value")
                return
            }
            
            guard let mouseButton = C2CMouseButton(rawValue: mouseButtonRaw) else {
                logger.warning("Mouse packet (header: \(headerDescription())) was invalid: Mouse button value (\(mouseButtonRaw)) was not one of the available choices")
                return
            }
            
            DispatchQueue.main.async { [self, x, y, mouseButton, header] in
                let (x, y) = scaleXY(x: x, y: y)
                let isLeftButton = (mouseButton == .Left)
                
                let eventType: CGEventType
                
                switch header.type {
                case .MouseDown:
                    eventType = isLeftButton ? .leftMouseDown : .rightMouseDown
                case .MouseUp:
                    eventType = isLeftButton ? .leftMouseUp : .rightMouseUp
                default:
                    preconditionFailure("mouseDownUp's header parameter is illegal")
                }
                
                let position = CGPoint(x: x, y: y)
                
                // mouseButton: "This parameter is ignored unless the mouseType parameter is kCGEventOtherMouseDown, kCGEventOtherMouseDragged, or kCGEventOtherMouseUp"
                guard let event = CGEvent(mouseEventSource: self.source, mouseType: eventType, mouseCursorPosition: position, mouseButton: .left) else {
                    logger.warning("Unable to create CGEvent for the mouse event at position (x: \(x), y: \(y)), and mouse button (\(mouseButton)). Packet Header: \(Self.headerDescription(header))")
                    return
                }
                
                temporalState.operate(on: event)
                
                event.post(tap: .cgSessionEventTap)
            }
        }
        
        /// This function may only be called on the main thread.
        private func scaleXY(x: Double, y: Double) -> (x: Double, y: Double) {
            // TODO: Cache this SF?
            let screenFrame = screen.frame
            let screenWidth = screenFrame.size.width
            let screenHeight = screenFrame.size.height
            
            let widthFactor = Double(outputWidth) / Double(screenWidth)
            let heightFactor = Double(outputHeight) / Double(screenHeight)
            
            return (x: x / widthFactor, y: y / heightFactor)
        }
        
        private func readXY(from data: inout ByteBuffer, headerDescription: () -> String) -> (x: Double, y: Double)? {
            guard let x = data.readFloat64(endianness: .big) else {
                logger.warning("Mouse packet (header: \(headerDescription())) was invalid: Not enough bytes for X value")
                return nil
            }
            
            guard let y = data.readFloat64(endianness: .big) else {
                logger.warning("Mouse packet (header: \(headerDescription())) was invalid: Not enough bytes for Y value")
                return nil
            }
            
            return (x: x, y: y)
        }
        
        private static func headerDescription(_ header: C2CPacketHeader) -> String {
            (try? JSONEncoder.encode(header, outputFormatting: .prettyPrinted)) ?? "[UNKNOWN HEADER DESCRIPTION]"
        }
    }
}
