using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.CompilerServices;

using Keys = System.Windows.Forms.Keys;

namespace exterioropenc2c
{
    public enum KeyboardHookMessageType : int
    {
        Invalid = -1,
        KeyDown = 0,
        KeyUp = 1,
        SysKeyDown = 2,
        SysKeyUp = 3
    }

    public class KeyboardHookEventArgs: EventArgs
    {
        /// <summary>
        /// The type of this KeyboardHookEvent. Will never be KeyboardHookMessageType.Invalid, or anything other than the normal values.
        /// </summary>
        public KeyboardHookMessageType Type { get; }

        /// <summary>
        /// The keys involved in this KeyboardHookEvent. Includes modifier keys.
        /// </summary>
        public Keys Keys { get; }

        /// <summary>
        /// The scancode involved in this KeyboardHookEvent.
        /// </summary>
        public uint ScanCode { get; }

        /// <summary>
        /// Set this property to true to prevent this KeyboardHookEvent from being passed.
        /// </summary>
        public bool Ignore { get; set; }

        public KeyboardHookEventArgs(KeyboardHookMessageType type, Keys keys, uint scanCode, bool ignore)
        {
            Type = type;
            Keys = keys;
            ScanCode = scanCode;
            Ignore = ignore;
        }
    }

    public partial class KeyboardHook: IDisposable
    {
        private readonly LowLevelKeyboardProc _hookCallback; // Store reference to prevent garbage collection
        private IntPtr _hookID = IntPtr.Zero;

        public event EventHandler<KeyboardHookEventArgs>? ReceivedEvent;

        public KeyboardHook()
        {
            _hookCallback = HookCallback;
        }

        public void Hook()
        {
            if (_hookID != IntPtr.Zero)
            {
                throw new InvalidOperationException("Cannot Hook an already hooked KeyboardHook");
            }

            _hookID = SetHook(_hookCallback);
            if (_hookID == IntPtr.Zero)
            {
                throw new Win32Exception();
            }
        }

        public void Unhook()
        {
            if (_hookID == IntPtr.Zero)
            {
                throw new InvalidOperationException("Cannot unhook a KeyboardHook which is not currently hooked.");
            }

            bool unhooked = NativeMethods.UnhookWindowsHookEx(_hookID);

            _hookID = IntPtr.Zero;

            if (!unhooked)
            {
                throw new Win32Exception();
            }
        }

        public void Dispose()
        {
            // When we dispose of a KeyboardHook, Hook() might not have always been called
            if (_hookID == IntPtr.Zero)
            {
                return;
            }

            Unhook();
        }

        private unsafe IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
        {
            if (nCode >= 0)
            {
                static KeyboardHookMessageType InvalidWParam()
                {
                    Environment.FailFast("LowLevelKeyboardProc wParam was invalid");
                    return KeyboardHookMessageType.Invalid;
                }

                KeyboardHookMessageType messageType = wParam switch
                {
                    WM_KEYDOWN => KeyboardHookMessageType.KeyDown,
                    WM_KEYUP => KeyboardHookMessageType.KeyUp,
                    WM_SYSKEYDOWN => KeyboardHookMessageType.SysKeyDown,
                    WM_SYSKEYUP => KeyboardHookMessageType.SysKeyUp,
                    _ => InvalidWParam()
                };

                uint vkCode = Unsafe.ReadUnaligned<uint>((void*)lParam);
                uint scanCode = Unsafe.ReadUnaligned<uint>((void*)(lParam + 4));

                if (vkCode < 1 || vkCode > 254)
                {
                    Environment.FailFast("LowLevelKeyboardProc lParam vkCode was not in the interval [1, 254]");
                    return 1;
                }

                Keys vKeys = (Keys)vkCode;
                if (!Enum.IsDefined(vKeys))
                {
                    Environment.FailFast("LowLevelKeyboardProc lParam vkCode was not in the list of possible values for System.Windows.Forms.Keys");
                    return 1;
                }

                short shiftState = NativeMethods.GetKeyState((int)Keys.ShiftKey); // VK_SHIFT
                short controlState = NativeMethods.GetKeyState((int)Keys.ControlKey); // VK_CONTROL
                short altState = NativeMethods.GetKeyState((int)Keys.Menu); // VK_MENU

                bool isShiftDown = (shiftState & 0x8000) == 0x8000;
                bool isControlDown = (controlState & 0x8000) == 0x8000;
                bool isAltDown = (altState & 0x8000) == 0x8000;

                if (isShiftDown)
                {
                    vKeys |= Keys.Shift;
                }

                if (isControlDown)
                {
                    vKeys |= Keys.Control;
                }

                if (isAltDown)
                {
                    vKeys |= Keys.Alt;
                }

                KeyboardHookEventArgs eventArgs = new(messageType, vKeys, scanCode, false);

                ReceivedEvent?.Invoke(this, eventArgs);

                if (eventArgs.Ignore)
                {
                    // Return a non-zero value
                    return 1;
                }
            }

            return NativeMethods.CallNextHookEx(_hookID, nCode, wParam, lParam);
        }

        private static IntPtr SetHook(LowLevelKeyboardProc proc)
        {
            using Process process = Process.GetCurrentProcess();

            ProcessModule? module = process.MainModule;
            if (module == null)
            {
                throw new InvalidOperationException("Could not get the current process module");
            }

            using (module)
            {
                IntPtr moduleHandle = NativeMethods.GetModuleHandle(module.ModuleName);
                if (moduleHandle == IntPtr.Zero)
                {
                    throw new Win32Exception();
                }

                return NativeMethods.SetWindowsHookEx(WH_KEYBOARD_LL, proc, moduleHandle, 0);
            }
        }
    }
}