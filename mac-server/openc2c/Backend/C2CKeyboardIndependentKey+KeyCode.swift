//
//  C2CKeyboardIndependentKey+KeyCode.swift
//  openc2c
//
//  Created by BB on 6/10/23.
//

import Foundation

extension C2CKeyboardIndependentKey {
    var keyCode: IndependentKeyCode? {
        // TODO: We could make the number-pad keys return a dependent key code, with a string for
        // That number pad key
        // E.G. an C2CKeyboardIndependentKey.Keypad0 will always produce "0"
        
        switch self {
        case .Invalid:
            return nil
        case .Escape:
            return .Escape
        case .Enter:
            return .Return
        case .Tab:
            return .Tab
        case .Backspace:
            return .Delete
        case .Insert:
            return nil//.Insert
        case .Delete:
            return .ForwardDelete
        case .Right:
            return .RightArrow
        case .Left:
            return .LeftArrow
        case .Down:
            return .DownArrow
        case .Up:
            return .UpArrow
        case .PageUp:
            return .PageUp
        case .PageDown:
            return .PageDown
        case .Home:
            return .Home
        case .End:
            return .End
        case .CapsLock:
            return .CapsLock
        case .ScrollLock:
            return nil//.ScrollLock
        case .NumLock:
            return nil//.NumLock
        case .PrintScreen:
            return nil//.PrintScreen
        case .Pause:
            return nil//.Pause
        case .F1:
            return .F1
        case .F2:
            return .F2
        case .F3:
            return .F3
        case .F4:
            return .F4
        case .F5:
            return .F5
        case .F6:
            return .F6
        case .F7:
            return .F7
        case .F8:
            return .F8
        case .F9:
            return .F9
        case .F10:
            return .F10
        case .F11:
            return .F11
        case .F12:
            return .F12
        case .F13:
            return .F13
        case .F14:
            return .F14
        case .F15:
            return .F15
        case .F16:
            return .F16
        case .F17:
            return .F17
        case .F18:
            return .F18
        case .F19:
            return .F19
        case .F20:
            return .F20
        case .F21:
            return nil//.F21
        case .F22:
            return nil//.F22
        case .F23:
            return nil//.F23
        case .F24:
            return nil//.F24
        case .F25:
            return nil//.F25
        case .Keypad0:
            return nil//.Keypad0
        case .Keypad1:
            return nil//.Keypad1
        case .Keypad2:
            return nil//.Keypad2
        case .Keypad3:
            return nil//.Keypad3
        case .Keypad4:
            return nil//.Keypad4
        case .Keypad5:
            return nil//.Keypad5
        case .Keypad6:
            return nil//.Keypad6
        case .Keypad7:
            return nil//.Keypad7
        case .Keypad8:
            return nil//.Keypad8
        case .Keypad9:
            return nil//.Keypad9
        case .KeypadDecimal:
            return nil//.KeypadDecimal
        case .KeypadDivide:
            return nil//.KeypadDivide
        case .KeypadMultiply:
            return nil//.KeypadMultiply
        case .KeypadSubtract:
            return nil//.KeypadSubtract
        case .KeypadAdd:
            return nil//.KeypadAdd
        case .KeypadEnter:
            return nil//.KeypadEnter
        case .KeypadEqual:
            return nil//.KeypadEqual
        case .ShiftLeft:
            return .Shift
        case .ControlLeft:
            return .Control
        case .AltLeft:
            return .Option
        case .SuperLeft:
            return .Command
        case .ShiftRight:
            return .RightShift
        case .ControlRight:
            return .RightControl
        case .AltRight:
            return .RightOption
        case .SuperRight:
            return .RightCommand
        case .Menu:
            return nil//.Menu
        case .Space:
            return .Space
        }
    }
}
