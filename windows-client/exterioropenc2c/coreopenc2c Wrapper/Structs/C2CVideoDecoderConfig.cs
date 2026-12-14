using System.Runtime.InteropServices;

namespace exterioropenc2c
{
    [StructLayout(LayoutKind.Sequential)]
    public struct C2CVideoDecoderConfig
    {
        public nuint numberBuffers;

        public C2CVideoDecoderConfig(nuint numberBuffers)
        {
            this.numberBuffers = numberBuffers;
        }
    }
}
