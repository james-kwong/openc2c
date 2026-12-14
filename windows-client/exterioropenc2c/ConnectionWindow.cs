// References:
// https://github.com/dotnet/Silk.NET/blob/main/examples/CSharp/Direct3D11%20Tutorials/Tutorial%201.2%20-%20Hello%20quad/Program.cs
// https://github.com/moonlight-stream/moonlight-qt/blob/master/app/streaming/video/ffmpeg.cpp
// https://github.com/moonlight-stream/moonlight-qt/blob/master/app/streaming/video/ffmpeg-renderers/d3d11va.cpp

using Silk.NET.Core.Native;
using Silk.NET.Direct3D.Compilers;
using Silk.NET.Direct3D11;
using Silk.NET.DXGI;
using Silk.NET.GLFW;
using Silk.NET.Input;
using Silk.NET.Maths;
using Silk.NET.Windowing;
using Silk.NET.Windowing.Glfw;
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.CompilerServices;
using System.Threading;
using Key = Silk.NET.Input.Key;
using MouseButton = Silk.NET.Input.MouseButton;

namespace exterioropenc2c
{
    public class ConnectionWindow: IDisposable
    {
        /// <summary>
        /// A lock for the device context
        /// </summary>
        private readonly object _deviceContextLock = new();

        /// <summary>
        /// The width of the decoded frames (and our texture). **NOT** the width of the window or framebuffer
        /// </summary>
        private readonly int _frameWidth;

        /// <summary>
        /// The height of the decoded frames (and our texture). **NOT** the height of the window or framebuffer
        /// </summary>
        private readonly int _frameHeight;

        /// <summary>
        /// The number of buffers to use for the Swap Chain
        /// </summary>
        private readonly uint _numberSwapChainBuffers;

        /// <summary>
        /// The base formatted string for the title of this window
        /// </summary>
        private readonly string _connectionTitle;

        /// <summary>
        /// Whether or not this window supports tearing (which is more efficient)
        /// </summary>
        private bool _supportsTearing;

        /// <summary>
        /// The WindowState before going fullscreen
        /// </summary>
        private WindowState _priorFullscreenWindowState;

        private readonly MainViewModel _viewModel;

        private readonly IWindow _window;
        private readonly KeyboardHook _keyboardHook;
        private readonly FrameCounter _frameCounter;

        // These variables are initialized within the Load event.

        // InitializeApis
        private Glfw _glfw;
        private DXGI _dxgi;
        private D3D11 _d3d11;
        private D3DCompiler _d3dCompiler;

        // InitializeInput
        private List<IMouse> _mice;
        private List<IKeyboard> _keyboards;

        // InitializeDevices
        private ComPtr<ID3D11Device> _device = default;
        private ComPtr<ID3D11DeviceContext> _deviceContext = default;
        private ComPtr<IDXGIFactory5> _factory = default;
        private ComPtr<IDXGISwapChain1> _swapchain = default;

#if DEBUG
        private CancellationTokenSource _debugQueueCancellationTokenSource;
#endif

        // InitializeShaders
        private ComPtr<ID3D11VertexShader> _vertexShader = default;
        private ComPtr<ID3D11PixelShader> _pixelShader = default;
        private ComPtr<ID3D11InputLayout> _inputLayout = default;
        private ComPtr<ID3D11SamplerState> _samplerState = default;

        // InitializeTextures
        private ComPtr<ID3D11Texture2D> _texture2D = default;

        private ComPtr<ID3D11ShaderResourceView> _luminanceShaderResourceView = default;
        private ComPtr<ID3D11ShaderResourceView> _chrominanceShaderResourceView = default;

        // InitializeBuffers
        private ComPtr<ID3D11Buffer> _vertexBuffer = default;
        private ComPtr<ID3D11Buffer> _indexBuffer = default;

        // InitializeSettings
        private ComPtr<ID3D11RenderTargetView> _renderTargetView = default;

        public ConnectionWindow(System.Windows.Window ownerWindow, MainViewModel viewModel)
        {
            Trace.Assert(viewModel.Config.HasValue, "ConnectionWindow created, but viewModel.Config is still null");

            // Working on local frame width & height
            int frameWidth = viewModel.Config.Value.width;
            int frameHeight = viewModel.Config.Value.height;

            uint numberSwapChainBuffers = viewModel.NumberSwapChainBuffers;
            Trace.Assert(numberSwapChainBuffers >= 2 && numberSwapChainBuffers <= 16, $"numberSwapChainBuffers is not between 2 and 16, as required: {numberSwapChainBuffers}");

            // Working on local connectionTitle
            string connectionTitle = $"{viewModel.Host}:{viewModel.Port} - {viewModel.Status}";

            // Working on local supports tearing & priorFullscreenWindowState
            const bool supportsTearing = false;
            const WindowState priorFullscreenWindowState = WindowState.Normal;

            // Working on local viewModel
            viewModel.FrameChanged += ViewModel_FrameChanged;

            // Working on local window
            
            // We need to dynamically calculate the optimal size w/ aspect ratio and position inside of the screen, because if the user specifies
            // Normal for the window state, this will work well with it, or if the user restores a Maximized WindowState back to Normal, then it will use this size as the default
            NativeScreen screen = NativeScreen.FromWpf(ownerWindow);
            Rectangle<double> screenArea = screen.WorkingArea.As<double>();

            // Round the title bar height up, to ensure that we can resize the window without having to move it
            double titleBarHeight = Math.Ceiling(System.Windows.SystemParameters.WindowCaptionHeight + System.Windows.SystemParameters.ResizeFrameHorizontalBorderHeight);

            screenArea.Origin.Y += titleBarHeight;
            screenArea.Size.Y -= titleBarHeight;

            Vector2D<double> size = ConnectionWindowHelpers.GetRatioCorrectedSize(screenArea.Size, new Vector2D<double>(frameWidth, frameHeight));
            Vector2D<double> position = ConnectionWindowHelpers.GetCenteredSizePosition(size, screenArea.Size) + screenArea.Origin;

            WindowOptions options = WindowOptions.Default with
            {
                IsVisible = true,
                ShouldSwapAutomatically = false,
                IsEventDriven = true, // We have to have some events still (e.g. mouse movement)
                IsContextControlDisabled = true,
                VideoMode = Silk.NET.Windowing.VideoMode.Default,
                PreferredDepthBufferBits = null,
                PreferredStencilBufferBits = null,
                PreferredBitDepth = null,
                Samples = null,
                Position = position.RoundedToInt(),
                Size = size.RoundedToInt(),
                FramesPerSecond = 0,
                UpdatesPerSecond = 0,
                API = GraphicsAPI.None,
                VSync = false,
                Title = connectionTitle,
                WindowState = viewModel.InitialWindowState,
                WindowBorder = WindowBorder.Resizable,
                TransparentFramebuffer = false,
                TopMost = false,
                SharedContext = null,
                WindowClass = null
            };

            IWindowPlatform? glfwPlatform = null;

            foreach (IWindowPlatform platform in Window.Platforms)
            {
                bool isGlfw = platform.GetType().FullName == "Silk.NET.Windowing.Glfw.GlfwPlatform";

                if (isGlfw && platform.IsApplicable && !platform.IsViewOnly)
                {
                    glfwPlatform = platform;
                    break;
                }
            }

            if (glfwPlatform == null)
            {
                throw new NotSupportedException("A usable GLFW platform was not found");
            }

            IWindow window = glfwPlatform.CreateWindow(options);

            window.Load += OnLoad;

            // Ignore any Update and Render events we may get
            //window.Update += OnUpdate;
            //window.Render += OnRender;

            window.FramebufferResize += OnFramebufferResize;
            window.Closing += OnClosing;

            // Working on local KeyboardHook
            KeyboardHook keyboardHook = new KeyboardHook();
            keyboardHook.ReceivedEvent += KeyboardHook_ReceivedEvent;

            // Working on local FrameCounter
            FrameCounter frameCounter = new FrameCounter();
            frameCounter.FPSMeasured += FrameCounter_FPSMeasured;

            // Working on member frame width & height
            _frameWidth = frameWidth;
            _frameHeight = frameHeight;

            _numberSwapChainBuffers = numberSwapChainBuffers;

            // Working on member connectionTitle
            _connectionTitle = connectionTitle;

            // Working on member supports tearing & priorFullscreenWindowState
            _supportsTearing = supportsTearing;
            _priorFullscreenWindowState = priorFullscreenWindowState;
            
            // Working on member viewModel
            _viewModel = viewModel;
            
            // Working on member window
            _window = window;

            // Working on member keyboardHook
            _keyboardHook = keyboardHook;

            // Working on member frameCounter
            _frameCounter = frameCounter;
        }

        // This method blocks until the Window is closed, while processing the event loop
        // This method may only ever be called once
        public void Run()
        {
            _frameCounter.Start();
            _keyboardHook.Hook();
            _window.Run();
        }

        // May only ever be called once
        public void Close()
        {
            _viewModel.FrameChanged -= ViewModel_FrameChanged;

            _window.Load -= OnLoad;
            _window.FramebufferResize -= OnFramebufferResize;
            _window.Closing -= OnClosing;

            // Should be safe; I believe that KeyboardHook events are executed on the main thread (that's why they need a target message loop to function on Console applications)
            _keyboardHook.ReceivedEvent -= KeyboardHook_ReceivedEvent;

            Trace.Assert(_mice != null, "_mice was null");
            Trace.Assert(_keyboards != null, "_keyboards was null");

            foreach (IMouse mouse in _mice)
            {
                mouse.MouseMove -= Mice_MouseMove;

                mouse.MouseDown -= Mice_MouseDown;
                mouse.MouseUp -= Mice_MouseUp;

                mouse.Scroll -= Mice_Scroll;
            }

            foreach (IKeyboard keyboard in _keyboards)
            {
                keyboard.KeyDown -= Board_KeyDown;
                keyboard.KeyUp -= Board_KeyUp;
            }

            // We wait until the _frameCounter is fully stopped before removing the event, just to be safe
            _frameCounter.Stop();
            _frameCounter.FPSMeasured -= FrameCounter_FPSMeasured;

            _keyboardHook.Unhook();
            _window.Close();
        }

        public void SetFullscreenState(bool fullscreen)
        {
            if (fullscreen)
            {
                _priorFullscreenWindowState = _window.WindowState;
                _window.WindowState = WindowState.Fullscreen;
            }
            else
            {
                // TODO: There's a bug with Silk.NET 2.17.1, where switching from Maximized to Fullscreen is bugged
                _window.WindowState = _priorFullscreenWindowState;
            }
        }

        public void ToggleFullscreenState()
        {
            SetFullscreenState(_window.WindowState != WindowState.Fullscreen);
        }

        /// <summary>
        /// Disposes this window & its resources. Precondition: One call to Run() has been made & has finished.
        /// </summary>
        public void Dispose()
        {
            _mice = null;
            _keyboards = null;

#if DEBUG
            _debugQueueCancellationTokenSource.Cancel();
            _debugQueueCancellationTokenSource.Dispose();
            _debugQueueCancellationTokenSource = null;
#endif

            _device.Dispose();
            _deviceContext.Dispose();
            _factory.Dispose();
            _swapchain.Dispose();

            _vertexShader.Dispose();
            _pixelShader.Dispose();
            _inputLayout.Dispose();
            _samplerState.Dispose();

            _texture2D.Dispose();

            _luminanceShaderResourceView.Dispose();
            _chrominanceShaderResourceView.Dispose();

            _vertexBuffer.Dispose();
            _indexBuffer.Dispose();

            _renderTargetView.Dispose();

            _d3dCompiler.Dispose();
            _d3d11.Dispose();
            _dxgi.Dispose();

            // We do not dispose _glfw because it's the exact same as _window's glfw (GetExistingAPI)
            // So by disposing it, and then the _window, we're double disposing
            // _glfw.Dispose();

            _frameCounter.Dispose();
            _keyboardHook.Dispose();
            _window.Dispose();

            // We're not disposing _viewModel; it still lives on
        }

        #region Event Handlers

        // Called on a different thread; accesses _deviceContext, so we must lock
        private unsafe void ViewModel_FrameChanged(object? sender, EventArgs e)
        {
            VideoDecoderFrame frame = _viewModel.Frame;

            Trace.Assert(
                frame.width == _frameWidth && frame.height == _frameHeight,
                $"frame.width and frame.height are not correct: {frame.width}x{frame.height}, instead of the correct {_frameWidth}x{_frameHeight}"
            );

            ID3D11Resource* texture = (ID3D11Resource*)frame.texture;
            uint textureArrayIndex = checked((uint)frame.textureArrayIndex);
            uint width = checked((uint)frame.width);
            uint height = checked((uint)frame.height);

            Box box = new(left: 0, top: 0, front: 0, right: width, bottom: height, back: 1);

            lock (_deviceContextLock)
            {
                // Tell the output merger about our render target view.
                // We need to re-bind the back-buffer every time because with FLIP_DISCARD, it's unbound after every Present call
                // (see https://devblogs.microsoft.com/directx/dxgi-flip-model/)
                _deviceContext.OMSetRenderTargets(1, ref _renderTargetView, ref Unsafe.NullRef<ID3D11DepthStencilView>());

                // Clear the render target to be all black ahead of rendering.
                _deviceContext.ClearRenderTargetView(_renderTargetView, ref ConnectionWindowResources.BACKGROUND_COLOR[0]);

                // Copy from the FFMPEG texture into our display texture
                _deviceContext.CopySubresourceRegion((ID3D11Resource*)_texture2D.Handle, 0, 0, 0, 0, texture, textureArrayIndex, &box);

                // Draw the quad.
                _deviceContext.DrawIndexed(6, 0, 0);

#if DEBUG
                if (!_supportsTearing)
                {
                    Debug.WriteLine("WARNING: TEARING IS NOT SUPPORTED");
                }

                Debug.Assert(_supportsTearing);
                //Debug.WriteLine($"Supports Tearing: {_supportsTearing}");
#endif

                // Present the drawn image.
                // If we support tearing, present with PresentAllowTearing, else, use 0
                // This is akin to:
                // https://github.com/moonlight-stream/moonlight-qt/blob/master/app/streaming/video/ffmpeg-renderers/d3d11va.cpp#L613
                _swapchain.Present(0, _supportsTearing ? DXGI.PresentAllowTearing : 0);
            }

            _frameCounter.AddFrame();
        }

        // Called on the main thread, **once, before any other thread touches _deviceContext, so therefore we don't need to lock**
        private unsafe void OnLoad()
        {
            Trace.Assert(App.Current.Dispatcher.CheckAccess(), "OnLoad was not called on the main thread");

            InitializeApis();

            InitializeInput();

            InitializeDevices();

            InitializeShaders();

            InitializeTextures();

            InitializeBuffers();

            InitializeSettings();

            // After we're done loading this window, our View (this Window) now gives the D3D11 Parameters
            _viewModel.D3D11Params = new VideoDecoderD3D11Parameters(
                 (IntPtr)_device.Handle,
                 (IntPtr)_deviceContext.Handle,
                 LockDeviceContext,
                 UnlockDeviceContext,
                 IntPtr.Zero
            );
        }

        // Called on the main thread, multiple times, and accesses _deviceContext, so therefore we need to lock
        private void OnFramebufferResize(Vector2D<int> newSize)
        {
            lock (_deviceContextLock)
            {
                // If the window resizes, we need to be sure to update the swapchain's back buffers.

                _renderTargetView.Dispose();
                _renderTargetView = null;

                // Sometimes, when we're minimizing the window, newSize.X and newSize.Y will be equal to zero
                // In this case, when zero is passed into ResizeBuffers width and height, it will use the size of the client area of the target window instead
                // However, when the window is minimized, the client area size is also zero
                // So it'll pick a reasonable default of 8 x 8

                // I'm leaving it because what else could we do? We could just not resize the window, and in that case it will leave a back-buffer size of 2560 x 1440
                // Conceptually, that's the same as an 8 x 8 size
                // But the con is we have to manually handle it as a special case and I'm afraid there're other scenarios where that's bad
                // So we let Direct3D handle it :)

                SilkMarshal.ThrowHResult
                (
                    _swapchain.ResizeBuffers(
                        0, // Preserve
                        checked((uint)newSize.X),
                        checked((uint)newSize.Y),
                        Format.FormatUnknown, // Preserve
                        _supportsTearing ? (uint)SwapChainFlag.AllowTearing : 0
                    )
                );

                InitializeSettings();

                // TODO: Redraw here?
            }
        }

        private void OnClosing()
        {
            _window.IsClosing = false;

            System.Windows.MessageBoxResult result = System.Windows.MessageBox.Show("Are you sure you want to close the connection?", "Confirm Close", System.Windows.MessageBoxButton.YesNoCancel, System.Windows.MessageBoxImage.Question, System.Windows.MessageBoxResult.Cancel);
            if (result != System.Windows.MessageBoxResult.Yes)
            {
                return;
            }

            _viewModel.ToggleConnectCommand.Execute(null);
        }

        private void KeyboardHook_ReceivedEvent(object? sender, KeyboardHookEventArgs e)
        {
            // Ensure that we're on the main thread
            Trace.Assert(App.Current.Dispatcher.CheckAccess(), "KeyboardHook_ReceivedEvent was not called on the main thread as requried");

            // Only care about the key event if we're the currently focused window
            IntPtr focusedWindow = NativeMethods.GetForegroundWindow();
            if (focusedWindow == IntPtr.Zero)
            {
                // No window is focused
                return;
            }

            IntPtr? windowHandle = _window.Native?.Win32?.Hwnd;
            if (!windowHandle.HasValue)
            {
                // Our window hasn't fully loaded yet perhaps, so ignore key events
                return;
            }

            if (windowHandle.Value != focusedWindow)
            {
                // We're not the focused window
                return;
            }

            static ICommand<(C2CKeyboardIndependentKey, string)> InvalidType()
            {
                Environment.FailFast("KeyboardHook_ReceivedEvent e.Type was invalid");
                return null;
            }

            ICommand<(C2CKeyboardIndependentKey, string)> command = e.Type switch
            {
                KeyboardHookMessageType.KeyDown or KeyboardHookMessageType.SysKeyDown => _viewModel.KeyDownCommand,
                KeyboardHookMessageType.KeyUp or KeyboardHookMessageType.SysKeyUp => _viewModel.KeyUpCommand,
                _ => InvalidType()
            };

            int scanCode = checked((int)e.ScanCode);

            // Check if it's a KeyDown event, and that we're toggling FullScreen
            if (command == _viewModel.KeyDownCommand && e.Keys == _viewModel.ToggleFullscreenShortcut)
            {
                // Prevent this fullscreen key from being sent to the guest
                e.Ignore = true;
                
                ToggleFullscreenState();
                return;
            }

            // TODO: Consider doing Alt + Tab?

            // We use direct == instead of HasFlag for LWin and RWin because they aren't modifier keys, like Control and Shift and Alt
            if (e.Keys == System.Windows.Forms.Keys.LWin)
            {
                e.Ignore = true;

                Board_KeyDownUp(Key.SuperLeft, scanCode, command);
            }
            else if (e.Keys == System.Windows.Forms.Keys.RWin)
            {
                e.Ignore = true;

                Board_KeyDownUp(Key.SuperRight, scanCode, command);
            }
        }

        private void FrameCounter_FPSMeasured(object? sender, FPSMeasuredEventArgs e)
        {
            double fps = e.FPS;

            App.Current.Dispatcher.BeginInvoke(new Action(() =>
            {
                _window.Title = $"{_connectionTitle} - {fps:f2} FPS";
            }));
        }

        #region Mouse Events

        private void Mice_MouseMove(IMouse mouse, System.Numerics.Vector2 position)
        {
            _viewModel.MouseMovedCommand.Execute(HostPointToGuest(position));
        }

        private void Mice_MouseDown(IMouse mouse, MouseButton button)
        {
            Mice_MouseDownUp(button, _viewModel.MouseDownCommand);
        }

        private void Mice_MouseUp(IMouse mouse, MouseButton button)
        {
            Mice_MouseDownUp(button, _viewModel.MouseUpCommand);
        }

        private void Mice_Scroll(IMouse mouse, ScrollWheel scrollWheel)
        {
            _viewModel.MouseScrollCommand.Execute((scrollWheel.X, scrollWheel.Y));
        }

        #endregion

        #region Keyboard Events

        private void Board_KeyDown(IKeyboard board, Key key, int scancode)
        {
            Board_KeyDownUp(key, scancode, _viewModel.KeyDownCommand);
        }

        private void Board_KeyUp(IKeyboard board, Key key, int scancode)
        {
            Board_KeyDownUp(key, scancode, _viewModel.KeyUpCommand);
        }

        #endregion Keyboard Events

        private void LockDeviceContext(IntPtr context)
        {
            System.Threading.Monitor.Enter(_deviceContextLock);
        }

        private void UnlockDeviceContext(IntPtr context)
        {
            System.Threading.Monitor.Exit(_deviceContextLock);
        }

        #endregion Events

        #region Initialization

        private void InitializeApis()
        {
            // Whether or not to force use of DXVK on platforms where native DirectX implementations are available
            const bool forceDxvk = false;

            // Get all of our API's
            _glfw = GlfwWindowing.GetExistingApi(_window);
            if (_glfw == null)
            {
                throw new InvalidOperationException("No existing Glfw API was found, when it should've been created earlier");
            }

            _dxgi = DXGI.GetApi(_window, forceDxvk);
            _d3d11 = D3D11.GetApi(_window, forceDxvk);
            _d3dCompiler = D3DCompiler.GetApi();
        }

        private void InitializeInput()
        {
            IInputContext input = _window.CreateInput();

            IReadOnlyList<IMouse> mice = input.Mice;
            IReadOnlyList<IKeyboard> keyboards = input.Keyboards;

            _mice = new List<IMouse>(mice);
            _keyboards = new List<IKeyboard>(keyboards);

            foreach (IMouse mouse in mice)
            {
                mouse.Cursor.CursorMode = CursorMode.Hidden;

                mouse.MouseMove += Mice_MouseMove;

                mouse.MouseDown += Mice_MouseDown;
                mouse.MouseUp += Mice_MouseUp;

                mouse.Scroll += Mice_Scroll;
            }

            foreach (IKeyboard keyboard in keyboards)
            {
                keyboard.KeyDown += Board_KeyDown;
                keyboard.KeyUp += Board_KeyUp;
            }
        }

        private unsafe void InitializeDevices()
        {
#if DEBUG
            const uint DEVICE_FLAGS = (uint)(CreateDeviceFlag.Debug | CreateDeviceFlag.VideoSupport);
#else
            const uint DEVICE_FLAGS = (uint)(CreateDeviceFlag.VideoSupport);
#endif

            // Create our D3D11 logical device.
            SilkMarshal.ThrowHResult
            (
                _d3d11.CreateDevice
                (
                    default(ComPtr<IDXGIAdapter>),
                    D3DDriverType.Hardware,
                    Software: default,
                    DEVICE_FLAGS,
                    null,
                    0,
                    D3D11.SdkVersion,
                    ref _device,
                    null,
                    ref _deviceContext
                )
            );

#if DEBUG
            // This literally causes insane CPU usage
            // This is a polling function which is why we get 1 Thread at max-utilization in Task-Manager

            // This is not supported under DXVK 
            // TODO: PR a stub into DXVK for this maybe?

            // Log debug messages for this device (given that we've enabled the debug flag). Don't do this in release code!

            _debugQueueCancellationTokenSource = new CancellationTokenSource();
            _device.SetInfoQueueCallback(msg => Debug.WriteLine(SilkMarshal.PtrToString((nint)msg.PDescription)), _debugQueueCancellationTokenSource.Token);
#endif

            // Create our swapchain.
            SwapChainDesc1 swapChainDesc = new(
                // Automatic sizing
                width: 0,
                height: 0,

                format: Format.FormatR8G8B8A8Unorm,

                stereo: false,

                // Don't use MSAA
                sampleDesc: new SampleDesc(1, 0),

                bufferUsage: DXGI.UsageRenderTargetOutput,

                bufferCount: _numberSwapChainBuffers, // This value must be between 2-16

                scaling: Scaling.None, // HWND SwapChains only support the DXGI_SCALING_NONE and DXGI_SCALING_STRETCH Scaling. (That was an exerpt from an error message)

                // Discard
                swapEffect: SwapEffect.FlipDiscard,

                alphaMode: AlphaMode.Unspecified,

                flags: 0
            );

            // Create our DXGI factory to allow us to create a swapchain. 
            _factory = _dxgi.CreateDXGIFactory<IDXGIFactory5>();

            int supportsTearing = 0;
            SilkMarshal.ThrowHResult(_factory.CheckFeatureSupport(Silk.NET.DXGI.Feature.PresentAllowTearing, &supportsTearing, sizeof(int)));

            switch (supportsTearing)
            {
                case 1:
                    swapChainDesc.Flags |= (uint)SwapChainFlag.AllowTearing;
                    _supportsTearing = true;
                    break;

                case 0:
                    Debug.WriteLine("System does not support tearing.");
                    _supportsTearing = false;
                    break;

                default:
                    // supportsTearing should be a BOOL; something went terribly wrong here
                    Environment.FailFast("_supportsTearing was neither 1 or 0; something went terribly wrong");
                    break;
            }

            // Create the swapchain.
            SilkMarshal.ThrowHResult
            (
                _factory.CreateSwapChainForHwnd
                (
                    _device,
                    _window.Native!.DXHandle!.Value,
                    in swapChainDesc,
                    null,
                    ref Unsafe.NullRef<IDXGIOutput>(),
                    ref _swapchain
                )
            );
        }

        private unsafe void InitializeShaders()
        {
            // See https://stackoverflow.com/a/57140009
            // Basically, ID3DBlob is version-neutral, but is currently just a typedef for ID3D10Blob
            ComPtr<ID3D10Blob> vertexCode = default;
            ComPtr<ID3D10Blob> vertexErrors = default;

            ComPtr<ID3D10Blob> pixelCode = default;
            ComPtr<ID3D10Blob> pixelErrors = default;

            try
            {
                // --------------- Compile vertex shader --------------- 

                HResult hr = _d3dCompiler.Compile
                (
                    in ConnectionWindowResources.YUV_IMAGE_SHADER_BYTES[0],
                    checked((nuint)ConnectionWindowResources.YUV_IMAGE_SHADER_BYTES.Length),
                    nameof(ConnectionWindowResources.YUV_IMAGE_SHADER_BYTES),
                    null, // No defines (#define)
                    ref Unsafe.NullRef<ID3DInclude>(), // No includes (#include)
                    "vs_main", // entrypoint
                    "vs_5_0", // There're only vertex shader models up to version 5 (there's a 5.1 I think but whatever (at least currently))
                    0,
                    0,
                    ref vertexCode,
                    ref vertexErrors
                );

                // Check for compilation errors.
                if (hr.IsFailure)
                {
                    if (vertexErrors.Handle is not null)
                    {
                        Debug.WriteLine(SilkMarshal.PtrToString((nint)vertexErrors.GetBufferPointer(), NativeStringEncoding.Ansi));
                    }

                    hr.Throw();
                }

                // --------------- Compile pixel shader --------------- 

                hr = _d3dCompiler.Compile
                (
                    in ConnectionWindowResources.YUV_IMAGE_SHADER_BYTES[0],
                    checked((nuint)ConnectionWindowResources.YUV_IMAGE_SHADER_BYTES.Length),
                    nameof(ConnectionWindowResources.YUV_IMAGE_SHADER_BYTES),
                    null, // No defines
                    ref Unsafe.NullRef<ID3DInclude>(), // No includes
                    "ps_main", // entrypoint
                    "ps_5_0", // There're only pixel shader models up to version 5 (there's a 5.1 I think but whatever (at least currently))
                    0,
                    0,
                    ref pixelCode,
                    ref pixelErrors
                );

                // Check for compilation errors.
                if (hr.IsFailure)
                {
                    if (pixelErrors.Handle is not null)
                    {
                        Debug.WriteLine(SilkMarshal.PtrToString((nint)pixelErrors.GetBufferPointer(), NativeStringEncoding.Ansi));
                    }

                    hr.Throw();
                }

                // --------------- Create vertex shader --------------- 

                SilkMarshal.ThrowHResult
                (
                    _device.CreateVertexShader
                    (
                        vertexCode.GetBufferPointer(),
                        vertexCode.GetBufferSize(),
                        ref Unsafe.NullRef<ID3D11ClassLinkage>(),
                        ref _vertexShader
                    )
                );

                // --------------- Create pixel shader --------------- 

                SilkMarshal.ThrowHResult
                (
                    _device.CreatePixelShader
                    (
                        pixelCode.GetBufferPointer(),
                        pixelCode.GetBufferSize(),
                        ref Unsafe.NullRef<ID3D11ClassLinkage>(),
                        ref _pixelShader
                    )
                );

                // Describe the layout of the input data for the shader.
                fixed (byte* positionName = SilkMarshal.StringToMemory("POS"))
                {
                    fixed (byte* texName = SilkMarshal.StringToMemory("TEXCOORD"))
                    {
                        // One of our vertices contains the following:
                        // 2 bytes of POS data, 2 bytes of TEXCOORD data

                        InputElementDesc[] inputElements = new InputElementDesc[2]
                        {
                            new InputElementDesc()
                            {
                                SemanticName = positionName,
                                SemanticIndex = 0, // Only used when there're duplicate SemanticNames
                                Format = Format.FormatR32G32Float,
                                InputSlot = 0,
                                AlignedByteOffset = 0,
                                InputSlotClass = InputClassification.PerVertexData,
                                InstanceDataStepRate = 0
                            },

                            new InputElementDesc()
                            {
                                SemanticName = texName,
                                SemanticIndex = 0, // Only used when there are multiple of the same semantic name, then this index denotes which one it is.
                                Format = Format.FormatR32G32Float,
                                InputSlot = 0,
                                AlignedByteOffset = 8, // This is 2 floats after the POS vertex description
                                InputSlotClass = InputClassification.PerVertexData,
                                InstanceDataStepRate = 0
                            }
                        };

                        SilkMarshal.ThrowHResult
                        (
                            _device.CreateInputLayout
                            (
                                in inputElements[0],
                                2,
                                vertexCode.GetBufferPointer(),
                                vertexCode.GetBufferSize(),
                                ref _inputLayout
                            )
                        );
                    }
                }
            }
            finally
            {
                // Clean up any resources.

                vertexCode.Dispose();
                vertexErrors.Dispose();

                pixelCode.Dispose();
                pixelErrors.Dispose();
            }

            SamplerDesc samplerDesc = new SamplerDesc()
            {
                Filter = Filter.MinMagMipLinear,
                AddressU = TextureAddressMode.Clamp,
                AddressV = TextureAddressMode.Clamp,
                AddressW = TextureAddressMode.Clamp,
                MipLODBias = 0.0f,
                MaxAnisotropy = 1,
                ComparisonFunc = ComparisonFunc.Always,
                MinLOD = 0.0f,
                MaxLOD = float.MaxValue
            };

            samplerDesc.BorderColor[0] = 0.0f;
            samplerDesc.BorderColor[1] = 0.0f;
            samplerDesc.BorderColor[2] = 0.0f;
            samplerDesc.BorderColor[3] = 0.0f;

            SilkMarshal.ThrowHResult(_device.CreateSamplerState(in samplerDesc, ref _samplerState));

            // Bind our shaders.
            _deviceContext.VSSetShader(_vertexShader, ref Unsafe.NullRef<ComPtr<ID3D11ClassInstance>>(), 0);
            _deviceContext.PSSetShader(_pixelShader, ref Unsafe.NullRef<ComPtr<ID3D11ClassInstance>>(), 0);

            _deviceContext.IASetInputLayout(_inputLayout);

            _deviceContext.PSSetSamplers(0, 1, ref _samplerState);
        }

        // Unsafe because of CreateTexture2D
        private unsafe void InitializeTextures()
        {
            Texture2DDesc textureDesc = new Texture2DDesc()
            {
                Width = checked((uint)_frameWidth),
                Height = checked((uint)_frameHeight),
                MipLevels = 1, // A mipmap = many smaller resolution images down a power of 2. A value of zero creates it down to 1x1 (256->128->64->...->1), so we set 1 so we only have 1 texture.
                ArraySize = 1,
                Format = Format.FormatNV12,
                SampleDesc = new SampleDesc(1, 0),
                Usage = Usage.Default, // We need read & write by the GPU (cause FFMPEG hardware decodes in GPU, and we copy into this texture as a destination from another GPU frame)

                // Many sources also only use ShaderResource (like Moonlight), but D3D11_BIND_RENDER_TARGET seems OK too? However that isn't needed probably.
                // D3D11_BIND_DECODER is also not needed because that type of texture creation is for the decoder to decode directly into.
                BindFlags = (uint)(BindFlag.ShaderResource), 

                CPUAccessFlags = (uint)CpuAccessFlag.None, // MARK: Ensure that CpuAccessFlag.None is always zero!
                MiscFlags = 0 // No mips
            };

            SilkMarshal.ThrowHResult(_device.CreateTexture2D(in textureDesc, null, ref _texture2D));

            ShaderResourceViewDesc luminanceSrvDesc = new ShaderResourceViewDesc()
            {
                Format = Format.FormatR8Unorm, // Luminance is one byte
                ViewDimension = D3DSrvDimension.D3D11SrvDimensionTexture2D,
            };

            luminanceSrvDesc.Texture2D.MostDetailedMip = 0;
            luminanceSrvDesc.Texture2D.MipLevels = 1;

            SilkMarshal.ThrowHResult(_device.CreateShaderResourceView(_texture2D, in luminanceSrvDesc, ref _luminanceShaderResourceView));

            ShaderResourceViewDesc chrominanceSrvDesc = new ShaderResourceViewDesc()
            {
                Format = Format.FormatR8G8Unorm, // Chrominance is 2 bytes
                ViewDimension = D3DSrvDimension.D3D11SrvDimensionTexture2D,
            };

            chrominanceSrvDesc.Texture2D.MostDetailedMip = 0;
            chrominanceSrvDesc.Texture2D.MipLevels = 1;

            SilkMarshal.ThrowHResult(_device.CreateShaderResourceView(_texture2D, in chrominanceSrvDesc, ref _chrominanceShaderResourceView));

            _deviceContext.PSSetShaderResources(0, 1, ref _luminanceShaderResourceView);
            _deviceContext.PSSetShaderResources(1, 1, ref _chrominanceShaderResourceView);
        }

        private unsafe void InitializeBuffers()
        {
            // Create our vertex buffer.
            BufferDesc bufferDesc = new BufferDesc
            {
                ByteWidth = checked((uint)(ConnectionWindowResources.VERTICES.Length * sizeof(float))),
                Usage = Usage.Immutable, // Moonlight uses Immutable for Vertex & Index buffer as well ; The GPU only needs to be able to read this
                BindFlags = (uint)BindFlag.VertexBuffer
            };

            fixed (float* vertexData = ConnectionWindowResources.VERTICES)
            {
                SubresourceData subresourceData = new SubresourceData
                {
                    PSysMem = vertexData
                };

                SilkMarshal.ThrowHResult(_device.CreateBuffer(in bufferDesc, in subresourceData, ref _vertexBuffer));
            }

            // Create our index buffer.
            bufferDesc = new BufferDesc
            {
                ByteWidth = checked((uint)(ConnectionWindowResources.INDICES.Length * sizeof(uint))),
                Usage = Usage.Immutable,
                BindFlags = (uint)BindFlag.IndexBuffer
            };

            fixed (uint* indexData = ConnectionWindowResources.INDICES)
            {
                SubresourceData subresourceData = new SubresourceData
                {
                    PSysMem = indexData
                };

                SilkMarshal.ThrowHResult(_device.CreateBuffer(in bufferDesc, in subresourceData, ref _indexBuffer));
            }

            // Update the input assembler to use our shader input layout, and associated vertex & index buffers.
            _deviceContext.IASetVertexBuffers(0, 1, _vertexBuffer, in ConnectionWindowResources.VERTEX_STRIDE, in ConnectionWindowResources.VERTEX_OFFSET);
            _deviceContext.IASetIndexBuffer(_indexBuffer, Format.FormatR32Uint, 0);
        }

        // Unsafe because of CreateRenderTargetView
        private unsafe void InitializeSettings()
        {
            // Obtain the framebuffer for the swapchain's backbuffer.
            using (ComPtr<ID3D11Texture2D> framebuffer = _swapchain.GetBuffer<ID3D11Texture2D>(0))
            {
                // Create a view over the render target.
                SilkMarshal.ThrowHResult(_device.CreateRenderTargetView(framebuffer, null, ref _renderTargetView));
            }

            // Update the rasterizer state with the current viewport.

            // Old code rendered to the entire window, causing aspect ratio issues
            // Viewport viewport = new Viewport(0, 0, _window.FramebufferSize.X, _window.FramebufferSize.Y, 0, 1);

            // New code maintains aspect ratio w/ black borders instead
            Vector2D<double> framebufferSize = _window.FramebufferSize.As<double>();

            Vector2D<double> renderTargetSize = ConnectionWindowHelpers.GetRatioCorrectedSize(framebufferSize, new Vector2D<double>(_frameWidth, _frameHeight));
            Vector2D<double> renderTargetPosition = ConnectionWindowHelpers.GetCenteredSizePosition(renderTargetSize, framebufferSize);

            Viewport viewport = new(
                (float)renderTargetPosition.X,
                (float)renderTargetPosition.Y,
                (float)renderTargetSize.X,
                (float)renderTargetSize.Y,
                0f,
                1f
            );

            _deviceContext.RSSetViewports(1, in viewport);

            // This doesn't have to be called every time we resize I'm pretty sure, however I bet it barely takes any overhead.
            _deviceContext.IASetPrimitiveTopology(D3DPrimitiveTopology.D3DPrimitiveTopologyTrianglelist);
        }

        #endregion Initialization

        #region Input Helpers

        private unsafe void Mice_MouseDownUp(MouseButton button, ICommand<ValueTuple<double, double, C2CMouseButton>> command)
        {
            C2CMouseButton? c2cButton = SilkInputConverter.SilkToC2CButton(button);
            if (!c2cButton.HasValue)
            {
                return;
            }

            WindowHandle* handle = GetWindowHandle();
            _glfw.GetCursorPos(handle, out double xOG, out double yOG);

            (double x, double y) = HostPointToGuest(xOG, yOG);

            command.Execute((x, y, c2cButton.Value));
        }

        private void Board_KeyDownUp(Key key, int scancode, ICommand<ValueTuple<C2CKeyboardIndependentKey, string>> command)
        {
            // Test if key is an independent key
            C2CKeyboardIndependentKey? independentKey = SilkInputConverter.SilkToC2CIndependentKey(key);
            if (independentKey.HasValue)
            {
                // Send a key command for an independent key
                // Here independentKey is never invalid (as post-conditioned by the converter)
                command.Execute((independentKey.Value, string.Empty));
                return;
            }

            // Convert the Silk.NET key to GLFW
            Keys? glfwKeys = SilkInputConverter.SilkToGLFWKey(key);
            if (!glfwKeys.HasValue)
            {
                // Very unusual / impossible right now; Silk.NET.Input.Key is the same as Silk.NET.GLFW.Keys
                return;
            }

            // Not an independent key, so try printing it
            string keyName = _glfw.GetKeyName((int)glfwKeys.Value, scancode);
            if (string.IsNullOrEmpty(keyName))
            {
                // Not an independent key, but also not printable...
                // Nothing we can do here; invalid key.
                return;
            }

            // Here keyName is not (null or empty).

            command.Execute(
                (C2CKeyboardIndependentKey.Invalid, keyName)
            );
        }

        private unsafe WindowHandle* GetWindowHandle()
        {
            WindowHandle* handle = GlfwWindowing.GetHandle(_window);
            if (handle == null)
            {
                throw new InvalidOperationException("Failed to get a native WindowHandle* from _window");
            }

            return handle;
        }

        private ValueTuple<double, double> HostPointToGuest(System.Numerics.Vector2 position)
        {
            return HostPointToGuest(position.X, position.Y);
        }

        // Returns (x, y) ready in the guest (remote) machine's size
        // (x, y) is passed in as screen coordinates
        private ValueTuple<double, double> HostPointToGuest(double x, double y)
        {
            // Screen coordinates (_window.Size) v.s. FramebufferSize (image-pixels (i.e, absolute))
            Vector2D<double> windowSize = _window.Size.As<double>();

            Vector2D<double> renderTargetSize = ConnectionWindowHelpers.GetRatioCorrectedSize(windowSize, new Vector2D<double>(_frameWidth, _frameHeight));
            Vector2D<double> renderTargetPosition = ConnectionWindowHelpers.GetCenteredSizePosition(renderTargetSize, windowSize);

            x = Math.Clamp(x, renderTargetPosition.X, renderTargetPosition.X + renderTargetSize.X);
            y = Math.Clamp(y, renderTargetPosition.Y, renderTargetPosition.Y + renderTargetSize.Y);

            x -= renderTargetPosition.X;
            y -= renderTargetPosition.Y;

            double xScale = ((double)_frameWidth) / renderTargetSize.X;
            double yScale = ((double)_frameHeight) / renderTargetSize.Y;

            return (x * xScale, y * yScale);
        }

        #endregion Input Helpers
    }
}
