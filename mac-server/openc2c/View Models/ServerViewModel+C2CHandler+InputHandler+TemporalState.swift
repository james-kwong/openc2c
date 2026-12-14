//
//  ServerViewModel+C2CHandler+InputHandler+TemporalState.swift
//  openc2c
//
//  Created by BB on 6/21/23.
//

import Foundation
import CoreGraphics
import AppKit

extension ServerViewModel.C2CHandler.InputHandler {
    /// Represents a Finite-State-Machine of temporal Mouse-Events (currently).
    struct TemporalState {
        private var leftMouseDown = false
        private var rightMouseDown = false
        
        private var leftClickCounter = ClickCounter()
        private var rightClickCounter = ClickCounter()
        
        init() {
            
        }
        
        // This was originally 2 separate functions, one that moved the FSM forward, the other that simply received the current FSM state into an event.
        // However I scrapped that in favor of 1 bigger function because it allows more fine-grained control only when it comes to the order of moveForward then load, or load then moveForward.
        // For example, mouseDown requires moveForward, then load, or else you will load the current state of the FSM (say 2 clicks), so now the mouseDown event has a click count of 2, then you will moveForward, but that doesn't change the click count so even though this was the third click, it still says 2.
        
        /// Moves the finite-state-machine forward using event as the input, and also outputs a byproduct of processing, that is the new updated event. The newly updated event takes into account the `event` parameter.
        mutating func operate(on event: CGEvent) {
            switch event.type {
                
            // Via experimental testing, we found that most OS's use the DOWN mouse action as an indicator for double-clicks.
            // So that means that if I press down, and wait 10 seconds, and then do an UP, and then a normal click, no double-click occurs because even though the UP spacing is within the double-click-interval, the DOWN spacing isn't.
            // That's how macOS and Windows seem to operate at least.
                
            case .leftMouseDown:
                leftMouseDown = true
                leftClickCounter.add()
                
                event.setIntegerValueField(.mouseEventClickState, value: Int64(leftClickCounter.runningCount))
                
            case .rightMouseDown:
                rightMouseDown = true
                rightClickCounter.add()
                
                event.setIntegerValueField(.mouseEventClickState, value: Int64(rightClickCounter.runningCount))
                
            case .leftMouseUp:
                leftMouseDown = false
                
                event.setIntegerValueField(.mouseEventClickState, value: Int64(leftClickCounter.runningCount))
                
            case .rightMouseUp:
                rightMouseDown = false
                
                event.setIntegerValueField(.mouseEventClickState, value: Int64(rightClickCounter.runningCount))

            // Via experimental testing, we found that most OS's cancel a double/triple click action on ANY mouse movement
            // (e.g. try clicking on multiple characters of a word within double-click interval, e.g. w|or|d where | is an insertion point)
                
            case .mouseMoved:
                // Give priority to the left mouse when both buttons are down and we are moving
                // Because we can't choose both leftMouseDragged & rightMouseDragged at the same time
                if leftMouseDown {
                    event.type = .leftMouseDragged
                }
                else if rightMouseDown {
                    event.type = .rightMouseDragged
                }
                
                fallthrough
            
            case .leftMouseDragged:
                fallthrough
                
            case .rightMouseDragged:
                leftClickCounter.reset()
                rightClickCounter.reset()
                
            default:
                break
            }
        }
    }
}

extension ServerViewModel.C2CHandler.InputHandler.TemporalState {
    fileprivate struct ClickCounter {
        var runningCount = 0
        var lastClickDate = Date.distantPast
        
        mutating func add() {
            let date = Date()
            
            if date.timeIntervalSince(lastClickDate) > NSEvent.doubleClickInterval {
                runningCount = 0
            }
            
            runningCount += 1
            
            // Cap to a limit of 3 clicks (macOS only supports up to triple clicks I think)
            runningCount = min(3, runningCount)
            
            lastClickDate = date
        }
        
        mutating func reset() {
            runningCount = 0
            lastClickDate = Date.distantPast
        }
    }
}
