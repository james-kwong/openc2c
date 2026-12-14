using System.Runtime.InteropServices;

namespace exterioropenc2c
{
    [StructLayout(LayoutKind.Sequential)]
    public struct C2CNetworkClientConfig
    {
        public uint sendTimeout;
        public uint receiveTimeout;

        public C2CNetworkClientConfig(uint sendTimeout, uint receiveTimeout)
        {
            this.sendTimeout = sendTimeout;
            this.receiveTimeout = receiveTimeout;
        }
    }
}
