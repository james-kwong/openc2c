# openc2c

Remote Desktop application for Windows -> macOS connections. Written in C++, C# and Swift

- Supports up to 120fps, 4k video streaming, *way* faster than Microsoft RDP (which doesn't support Windows -> mac anyways) or VNC.
- As fast as Parsec.
- Supports H.264 and HEVC video encodings, with hardware acceleration support on both the macOS server side and Windows client.

## No AI used at all

openc2c was written over 3 months from March to June/July 2023, before ChatGPT (became good)

## How it works

### Minimal allocations & copying of buffers

- On the macOS server, VideoToolbox outputs compressed video frames and these are copied only *once* into a preallocated buffer. This buffer is used for sending all frames and is practically never re-allocated. Also, the entire packet is sent at once (metadata + video frame) instead of letting SwiftNIO do extra buffering

- On the client side, frame data received from the socket is copied exactly *once*. Instead of allocating memory for each frame, we use a lock free queue which contains a fixed number of AVPacket's (data buffer) that are recycled. That is, as soon as ffmpeg sends the frame data to the GPU for decoding, that buffer is recycled. Therefore, there's **zero allocations** when receiving frames.

- Same buffer recycling lock-free queue is used when sending keyboard & mouse packets, to achieve zero allocations. After building a packet it is sent with Nagle's algorithm disabled (to avoid extra buffering in the WinSock itself) & to facilitate real-time communucation

- My favorite optimization is that decoded frame data (since it is raw pixels, it can be huge, e.g. for a 4k frame 25 MB!!) is **never** copied to the CPU. Not on the macOS server or on the client. 

- This is key to achieving *very low latency*. 

- A more naive method would have the GPU decode the video frames, copy to RAM, then render via whatever means (which eventually goes back to the GPU). For openc2c, we use C# Silk.NET for rendering, which uses D3D11. Therefore, we can link these textures to FFMPEG using a D3D11 hardware-accelerated decoder. So raw video frames are outputted from the decoder on the GPU, copied to a display texture, then rendered with a YUV-RGB shader, and finally presented with the flip model.

### Architecture

- **`mac-server/`** is written in SwiftUI with MVVM.
- **`windows-client/libopenc2c`** is a small C++ reusable wrapper around some FFMPEG APIs and WinSock2
- **`windows-client/coreopenc2c`**, C++, contains state machine logic for the client app and is decoupled from the UI
- **`windows-client/exterioropenc2c`** is a C# WPF app. Uses Silk.NET/GLFW w/ D3D11 to render frames efficiently

## Building

- `mac-server/` builds with Xcode on macOS 13+ (iirc)
- `windows-client/` build with Visual Studio 2022 and C++ 20 (iirc). need to add ffmpeg binaries

## Deps

- Need ffmpeg and moodycamel readerwriterqueue
