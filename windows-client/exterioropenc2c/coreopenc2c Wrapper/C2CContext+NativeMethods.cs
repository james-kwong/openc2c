using System;
using System.Runtime.InteropServices;

namespace exterioropenc2c
{
    public partial class C2CContext
    {
        public static class NativeMethods
        {
            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern void c2ccontext_free(IntPtr ptr);

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern IntPtr c2ccontext_construct(C2CContextReceivedFrame receivedFrame, C2CContextThreadExited threadExited, C2CContextPrepareVideoDecoder prepareVideoDecoder);

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern C2CContextExitStatus c2ccontext_connect(
                IntPtr context,
                [MarshalAs(UnmanagedType.LPStr)] string host,
                [MarshalAs(UnmanagedType.LPStr)] string port,
                C2CNetworkClientConfig networkClientConfig,
                C2CVideoDecoderConfig videoDecoderConfig
            );

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern C2CContextExitStatus c2ccontext_disconnect(IntPtr context);

            #region Events

            // Mouse Events

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern void c2ccontext_mouseMoved(IntPtr context, double x, double y);

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern void c2ccontext_mouseDown(IntPtr context, double x, double y, C2CMouseButton mouseButton);

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern void c2ccontext_mouseUp(IntPtr context, double x, double y, C2CMouseButton mouseButton);

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern void c2ccontext_mouseScroll(IntPtr context, double xOffset, double yOffset);

            // Keyboard Events

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern unsafe void c2ccontext_keyDown(IntPtr context, C2CKeyboardIndependentKey key, byte* keyName, nuint keyNameLength);

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern unsafe void c2ccontext_keyUp(IntPtr context, C2CKeyboardIndependentKey key, byte* keyName, nuint keyNameLength);

            #endregion Events

            [DllImport("coreopenc2c.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            public static extern void c2ccontext_destruct(IntPtr context);
        }
    }
}
