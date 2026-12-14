using System;
using System.Runtime.InteropServices;

namespace exterioropenc2c
{
    [StructLayout(LayoutKind.Sequential)]
    public struct VideoDecoderFrame
    {
        public IntPtr texture;
        public IntPtr textureArrayIndex;
        
        public int width;
        public int height;

        public VideoDecoderFrame(IntPtr texture, IntPtr textureArrayIndex, int width, int height)
        {
            this.texture = texture;
            this.textureArrayIndex = textureArrayIndex;
            this.width = width;
            this.height = height;
        }
    }
}
