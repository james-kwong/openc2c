using System;
using System.Buffers;
using System.Diagnostics;
using System.Text;

namespace exterioropenc2c
{
    public partial class C2CContext: IDisposable
    {
        private readonly IntPtr _handle;

        public C2CContext(C2CContextReceivedFrame receivedFrame, C2CContextThreadExited threadExited, C2CContextPrepareVideoDecoder prepareVideoDecoder)
        {
            _handle = NativeMethods.c2ccontext_construct(receivedFrame, threadExited, prepareVideoDecoder);
        }

        public static void Free(IntPtr data)
        {
            NativeMethods.c2ccontext_free(data);
        }

        public C2CContextExitStatus Connect(string host, string port, C2CNetworkClientConfig networkClientConfig, C2CVideoDecoderConfig videoDecoderConfig)
        {
            return NativeMethods.c2ccontext_connect(_handle, host, port, networkClientConfig, videoDecoderConfig);
        }
        
        public C2CContextExitStatus Disconnect()
        {
            return NativeMethods.c2ccontext_disconnect(_handle);
        }

        #region Events

        // Mouse Events

        public void MouseMoved(double x, double y)
        {
            NativeMethods.c2ccontext_mouseMoved(_handle, x, y);
        }

        public void MouseDown(double x, double y, C2CMouseButton mouseButton)
        {
            NativeMethods.c2ccontext_mouseDown(_handle, x, y, mouseButton);
        }

        public void MouseUp(double x, double y, C2CMouseButton mouseButton)
        {
            NativeMethods.c2ccontext_mouseUp(_handle, x, y, mouseButton);
        }

        public void MouseScroll(double xOffset, double yOffset)
        {
            NativeMethods.c2ccontext_mouseScroll(_handle, xOffset, yOffset);
        }

        // Keyboard Events

        public unsafe void KeyDown(C2CKeyboardIndependentKey key, string keyName)
        {
            KeyDownUp(&NativeMethods.c2ccontext_keyDown, key, keyName);
        }

        public unsafe void KeyUp(C2CKeyboardIndependentKey key, string keyName)
        {
            KeyDownUp(&NativeMethods.c2ccontext_keyUp, key, keyName);
        }

        #endregion

        public void Dispose()
        {
            NativeMethods.c2ccontext_destruct(_handle);
        }

        private unsafe void KeyDownUp(delegate*<IntPtr, C2CKeyboardIndependentKey, byte*, nuint, void> func, C2CKeyboardIndependentKey key, string keyName)
        {
            Trace.Assert(key == C2CKeyboardIndependentKey.Invalid ? !string.IsNullOrEmpty(keyName) : string.IsNullOrEmpty(keyName), "Either key or keyName can be valid, but not both or neither.");

            // The independent key is valid, so there's no keyName
            if (key != C2CKeyboardIndependentKey.Invalid)
            {
                func(_handle, key, null, 0);
                return;
            }

            // The independent key is invalid, so there's a keyName

            int maxBytes = Encoding.UTF8.GetMaxByteCount(keyName.Length);

            byte[]? array = null;

            try
            {
                Span<byte> buffer;

                if (maxBytes <= 64)
                {
                    buffer = stackalloc byte[maxBytes];
                }
                else
                {
                    array = ArrayPool<byte>.Shared.Rent(maxBytes);
                    buffer = array;
                }

                nuint bytesWritten = checked((nuint)Encoding.UTF8.GetBytes(keyName, buffer));

                fixed (byte* ptr = buffer)
                {
                    func(_handle, key, ptr, bytesWritten);
                }
            }
            finally
            {
                if (array != null)
                {
                    ArrayPool<byte>.Shared.Return(array);
                }
            }
        }
    }
}
