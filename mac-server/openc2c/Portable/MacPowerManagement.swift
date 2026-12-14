//
//  MacPowerManagement.swift
//  openc2c
//
//  Created by BB on 6/21/23.
//

import Foundation
import IOKit.pwr_mgt


//func callback(refcon: UnsafeMutableRawPointer?, service: io_service_t, messageType: UInt32, messageArgument: UnsafeMutableRawPointer?) -> Void {
//    print("Callback called!!!")
//
//    let testPtr = refcon!.assumingMemoryBound(to: Test.self)
//    guard let ses = testPtr.pointee.ses else {
//        print("NO SESSION")
//        return
//    }
//
//    switch messageType {
//    case systemWillSleep():
//        print("Will sleep")
//        IOAllowPowerChange(ses, Int(bitPattern: messageArgument))
//        break
//    case systemCanSleep():
//        print("Can sleep")
//        IOAllowPowerChange(ses, Int(bitPattern: messageArgument))
//        break
//    case willPowerOn():
//        print("WILL power on")
//        break
//    case hasPoweredOn():
//        print("Has powered on")
//        break
//    default:
//        print("UNKNOWN: \(messageType)")
//    }
//}
//
//struct Test {
//    var ses: io_connect_t?
//}

class MacPowerManagement {
    
//    static var hasRegisterd = false
    static func wakeFromSleep() {
//        let date = Date()
//        let ret = IOPMSchedulePowerEvent(date as CFDate, Bundle.main.bundleIdentifier! as CFString, kIOPMAutoWake as CFString)
//        if ret == kIOReturnSuccess {
//            print("Success schedule")
//        }
//        else {
//            print("Fail schedule: \(ret)")
//        }
        
//        if !hasRegisterd {
//            var ptr = UnsafeMutablePointer<Test>.allocate(capacity: 1)
//            ptr.pointee = Test(ses: nil)
//
//            var port: IONotificationPortRef?
//            var notifier: io_object_t = 0
//
//            let ses = IORegisterForSystemPower(ptr, &port, callback, &notifier)
//            ptr.pointee = Test(ses: ses)
//
//            if ses == MACH_PORT_NULL {
//                print("FAILED")
//            }
//            else {
//                print("Success register")
//
//    //            let machPort = IONotificationPortGetMachPort(port!)
//    //
//
//                CFRunLoopAddSource(CFRunLoopGetCurrent(), IONotificationPortGetRunLoopSource(port).takeRetainedValue(), .defaultMode)
//                hasRegisterd = true
//            }
//        }
        
        var assertionID = IOPMAssertionID()
        IOPMAssertionDeclareUserActivity("openc2c Waking" as CFString, kIOPMUserActiveRemote, &assertionID)
    }
}
