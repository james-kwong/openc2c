//
//  FrameCounter.swift
//  openc2c
//
//  Created by BB on 6/15/23.
//

import Foundation
import Atomics

class FrameCounter: ObservableObject {
    // Always updated from the main thread
    @Published private(set) var fps: Double = 0
    
    private let queue: DispatchQueue
    private let timer: DispatchSourceTimer
    private let cancelSemaphore: DispatchSemaphore
    
    // May be updated from multiple threads
    private var framesCounted = ManagedAtomic<Int>(0)
    
    // May only be updated from queue
    private var lastFrameMeasureTime: ContinuousClock.Instant?
    
    init() {
        queue = DispatchQueue(label: "com.yc.openc2c.FrameCounter.queue", qos: .userInteractive)
        timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        cancelSemaphore = DispatchSemaphore(value: 0)
        
        timer.setEventHandler(handler: timerTick)
        timer.setCancelHandler(handler: cancelHandler)
        timer.schedule(deadline: .now(), repeating: .seconds(1), leeway: .nanoseconds(0))
    }
    
    deinit {
        timer.cancel()
        
        cancelSemaphore.wait()
        
        // This fully ensures all events have been processed, including the cancellationHandler fully :)
        queue.sync {
            // Do nothing
        }
    }
    
    func start() {
        timer.resume()
    }
    
    func stop() {
        // MARK: This method functioning properly relies on the supposed fact that after suspend() returns,
        // No more blocks to the queue will be submitted.
        // Docs: "The suspension occurs after completion of any blocks running at the time of the call"
        
        timer.suspend()
        
        // Wait until the events stop coming, just to be sure
        
        queue.sync {
            self.framesCounted.store(0, ordering: .sequentiallyConsistent)
            self.lastFrameMeasureTime = nil
        }
    }
    
    func addFrame() {
        framesCounted.wrappingIncrement(ordering: .sequentiallyConsistent)
    }
    
    private func timerTick() {
        let counter = framesCounted.load(ordering: .sequentiallyConsistent)
        let time = ContinuousClock.now
        
        // Immediately reset the counter so there's a greater chance that any addFrame() calls will remain for the next iteration
        framesCounted.store(0, ordering: .sequentiallyConsistent)
        
        guard let lastFrameMeasureTime else {
            lastFrameMeasureTime = time
            return
        }
        
        let duration = time - lastFrameMeasureTime
        let totalSeconds = Double(duration.components.seconds) + (Double(duration.components.attoseconds) / 1e18)
        
        let fps = Double(counter) / totalSeconds
        DispatchQueue.main.async { [weak self, fps] in
            self?.fps = fps
        }
        
        // Ensures that any addFrame() calls are properly accounted for (their duration), so these few LOC's above don't skew the measurement
        self.lastFrameMeasureTime = time
    }
    
    private func cancelHandler() {
        cancelSemaphore.signal()
    }
}
