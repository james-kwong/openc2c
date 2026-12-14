using System;
using System.Runtime.InteropServices;

namespace exterioropenc2c
{
    [StructLayout(LayoutKind.Sequential)]
    public struct C2CInitializationConfigPacket : IEquatable<C2CInitializationConfigPacket>
    {
        public C2CCodec codec;

        public int width;
        public int height;

        public C2CInitializationConfigPacket(C2CCodec codec, int width, int height)
        {
            this.codec = codec;
            this.width = width;
            this.height = height;
        }

        public override bool Equals(object? obj)
        {
            return obj is C2CInitializationConfigPacket packet && Equals(packet);
        }

        public bool Equals(C2CInitializationConfigPacket other)
        {
            return codec == other.codec &&
                   width == other.width &&
                   height == other.height;
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(codec, width, height);
        }

        public static bool operator ==(C2CInitializationConfigPacket left, C2CInitializationConfigPacket right)
        {
            return left.Equals(right);
        }

        public static bool operator !=(C2CInitializationConfigPacket left, C2CInitializationConfigPacket right)
        {
            return !(left == right);
        }
    }
}
