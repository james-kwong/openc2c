using System;
using System.Runtime.InteropServices;
using System.Text;

namespace exterioropenc2c
{
    [StructLayout(LayoutKind.Sequential)]
    public struct C2CContextExitStatus: IDisposable
    {
        public IntPtr message;
        public nuint messageLength;

        // We can't marshal a bool back even if we specify UnmanagedType.I1 or U1, because a bool is non-blittable,
        // and according to https://learn.microsoft.com/en-us/dotnet/framework/interop/blittable-and-non-blittable-types
        // We can't return non-blittable structures as return types
        public byte hasError;

        public unsafe string? GetMessage()
        {
            if (message != IntPtr.Zero && messageLength > 0)
            {
                return Encoding.UTF8.GetString((byte*)message, checked((int)messageLength));
            }

            return null;
        }

        public bool GetHasError() => hasError != 0;

        public void Dispose()
        {
            C2CContext.Free(message);
        }
    }
}
