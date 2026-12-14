using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace exterioropenc2c
{
    [StructLayout(LayoutKind.Sequential)]
    public struct VideoDecoderD3D11Parameters : IEquatable<VideoDecoderD3D11Parameters>
    {
        public IntPtr device;
        public IntPtr deviceContext;

        public VideoDecoderLock @lock;
        public VideoDecoderUnlock unlock;
        public IntPtr lockContext;

        public VideoDecoderD3D11Parameters(IntPtr device, IntPtr deviceContext, VideoDecoderLock @lock, VideoDecoderUnlock unlock, IntPtr lockContext)
        {
            this.device = device;
            this.deviceContext = deviceContext;
            this.@lock = @lock;
            this.unlock = unlock;
            this.lockContext = lockContext;
        }

        public override bool Equals(object? obj)
        {
            return obj is VideoDecoderD3D11Parameters parameters && Equals(parameters);
        }

        public bool Equals(VideoDecoderD3D11Parameters other)
        {
            return device.Equals(other.device) &&
                   deviceContext.Equals(other.deviceContext) &&
                   EqualityComparer<VideoDecoderLock>.Default.Equals(@lock, other.@lock) &&
                   EqualityComparer<VideoDecoderUnlock>.Default.Equals(unlock, other.unlock) &&
                   lockContext.Equals(other.lockContext);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(device, deviceContext, @lock, unlock, lockContext);
        }

        public static bool operator ==(VideoDecoderD3D11Parameters left, VideoDecoderD3D11Parameters right)
        {
            return left.Equals(right);
        }

        public static bool operator !=(VideoDecoderD3D11Parameters left, VideoDecoderD3D11Parameters right)
        {
            return !(left == right);
        }
    }
}
