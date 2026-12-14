using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Net.Sockets;
using System.Runtime.CompilerServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Input;
using Keys = System.Windows.Forms.Keys;
using WindowState = Silk.NET.Windowing.WindowState;

namespace exterioropenc2c
{
    public class MainViewModel: INotifyPropertyChanged
    {
        private class DisconnectionState
        {
            public bool IsCancelled { get; set; }
            public bool HasFirstThreadExited { get; set; }
        }

        public class MessageBoxRequestedEventArgs: EventArgs
        {
            public string Text { get; }
            public string Caption { get; }
            public MessageBoxIcon Icon { get; }
            public MessageBoxButtons Buttons { get; }
            public MessageBoxResult Result { get; set; }

            public MessageBoxRequestedEventArgs(string text, string caption, MessageBoxIcon icon, MessageBoxButtons buttons, MessageBoxResult defaultResult)
            {
                Text = text;
                Caption = caption;
                Icon = icon;
                Buttons = buttons;
                Result = defaultResult;
            }
        }

        // Delegates handles (prevent GC)
        private readonly C2CContextReceivedFrame _receivedFrameCallback;
        private readonly C2CContextThreadExited _threadExitedCallback;
        private readonly C2CContextPrepareVideoDecoder _prepareVideoDecoderCallback;

        private readonly C2CContext _c2cContext;

        // Main thread

        // Program configuration state
        private DisconnectionState? _disconnectionState;

        /// <summary>
        /// Whether or not the user is currently in the "connected" state. Just because this is true, doesn't mean the connection window is showing (that's when the handshake is completed)
        /// </summary>
        private bool _isConnected;
        private bool _connectionWindowShowing;

        private VideoDecoderD3D11Parameters? _d3d11Params;
        private C2CInitializationConfigPacket? _config;

        // User configuration
        private bool _isBasicSettingsExpanded;
        private bool _isAdvancedSettingsExpanded;

        private string _host;
        private string _port;

        private bool _sendWakePackets;
        private string _wakeUpPort;
        private string _maxWakeUpTime;

        private bool _measureLatency;
        private string 

        private WindowState _initialWindowState;
        private Keys _toggleFullscreenShortcut;
        
        private uint _sendTimeout;
        private uint _receiveTimeout;

        private uint _numberVideoDecoderBuffers;
        private uint _numberSwapChainBuffers;

        // Events
        public event PropertyChangedEventHandler? PropertyChanged;
        public event EventHandler<MessageBoxRequestedEventArgs>? MessageBoxRequested;

        // Not main thread

        // Program configuration state

        // Not nullable because anybody who accesses this shall only access it in FrameChanged
        private VideoDecoderFrame _frame;

        // Events

        /// <summary>
        /// Notified on another thread whenever Frame changes. It's safe to add a handler to this property **only** before assigning D3D11Params. It's safe to remove a handler from this property **only** after ConnectionWindowShowing is assigned to false.
        /// </summary>
        public event EventHandler? FrameChanged;

        #region Properties

        public bool IsConnected
        {
            get => _isConnected;
            set
            {
                if (_isConnected != value)
                {
                    _isConnected = value;

                    OnPropertyChanged();

                    OnPropertyChanged(nameof(IsntConnected));
                    OnPropertyChanged(nameof(EditingWakeUpEnabled));

                    OnPropertyChanged(nameof(ToggleConnectButtonText));
                    OnPropertyChanged(nameof(Status));
                }
            }
        }

        public bool IsntConnected
        {
            get => !_isConnected;
        }

        public string ToggleConnectButtonText => _isConnected ? "Disconnect" : "Connect";

        /// <summary>
        /// One Way Property; the View cannot change this property, only read it. We (MainViewModel) can change this property.
        /// </summary>
        public bool ConnectionWindowShowing
        {
            get => _connectionWindowShowing;
            private set
            {
                if (_connectionWindowShowing != value)
                {
                    _connectionWindowShowing = value;
                    OnPropertyChanged();
                }
            }
        }

        /// <summary>
        /// This is a One-Way property; the View can change this property, but we (MainViewModel) cannot change this property internally, it can only read it.
        /// </summary>
        public VideoDecoderD3D11Parameters? D3D11Params
        {
            get => _d3d11Params;
            set
            {
                // We can rely on this comparison to work, because every time the connection window disappears, the D3D11Params are set back to null
                if (_d3d11Params != value)
                {
                    _d3d11Params = value;
                    OnPropertyChanged();
                }
            }
        }

        /// <summary>
        /// One Way Property; the View cannot change this property, only read it. We (MainViewModel) can change this property.
        /// </summary>
        public C2CInitializationConfigPacket? Config
        {
            get => _config;
            private set
            {
                // We can rely on this comparison to work, because every time the connection window disappears, Config is set back to null

                if (_config != value)
                {
                    _config = value;

                    OnPropertyChanged();
                    OnPropertyChanged(nameof(Status));
                }
            }
        }

        public string Status
        {
            get
            {
                if (!IsConnected)
                {
                    return "Not connected";
                }

                if (!Config.HasValue)
                {
                    return "Connected, handshake pending...";
                }

                return $"{Config.Value.codec} ({Config.Value.width} x {Config.Value.height})";
            }
        }

        // User configuration

        public bool IsBasicSettingsExpanded
        {
            get => _isBasicSettingsExpanded;
            set
            {
                if (_isBasicSettingsExpanded != value)
                {
                    _isBasicSettingsExpanded = value;
                    OnPropertyChanged();
                }
            }
        }

        public bool IsAdvancedSettingsExpanded
        {
            get => _isAdvancedSettingsExpanded;
            set
            {
                if (_isAdvancedSettingsExpanded != value)
                {
                    _isAdvancedSettingsExpanded = value;
                    OnPropertyChanged();
                }
            }
        }

        public string Host
        {
            get => _host;
            set
            {
                if (_host != value)
                {
                    _host = value;
                    OnPropertyChanged();
                }
            }
        }

        public string Port
        {
            get => _port;
            set
            {
                if (_port != value)
                {
                    _port = value;
                    OnPropertyChanged();
                }
            }
        }

        public bool SendWakePackets
        {
            get => _sendWakePackets;
            set
            {
                if (_sendWakePackets != value)
                {
                    _sendWakePackets = value;
                    OnPropertyChanged();

                    OnPropertyChanged(nameof(EditingWakeUpEnabled));
                }
            }
        }

        public string WakeUpPort
        {
            get => _wakeUpPort;
            set
            {
                if (_wakeUpPort != value)
                {
                    _wakeUpPort = value;
                    OnPropertyChanged();
                }
            }
        }

        public string MaxWakeUpTime
        {
            get => _maxWakeUpTime;
            set
            {
                if (_maxWakeUpTime != value)
                {
                    _maxWakeUpTime = value;
                    OnPropertyChanged();
                }
            }
        }

        public bool EditingWakeUpEnabled => IsntConnected && SendWakePackets;

        public WindowState InitialWindowState
        {
            get => _initialWindowState;
            set
            {
                if (_initialWindowState != value)
                {
                    _initialWindowState = value;
                    OnPropertyChanged();
                }
            }
        }

        public static readonly IReadOnlyList<WindowState> InitialWindowStateChoices = Enum.GetValues<WindowState>();

        public Keys ToggleFullscreenShortcut
        {
            get => _toggleFullscreenShortcut;
            set
            {
                if (_toggleFullscreenShortcut != value)
                {
                    _toggleFullscreenShortcut = value;
                    OnPropertyChanged();
                }
            }
        }

        public uint SendTimeout
        {
            get => _sendTimeout;
            set
            {
                if (_sendTimeout != value)
                {
                    _sendTimeout = value;
                    OnPropertyChanged();
                }
            }
        }

        public uint ReceiveTimeout
        {
            get => _receiveTimeout;
            set
            {
                if (_receiveTimeout != value)
                {
                    _receiveTimeout = value;
                    OnPropertyChanged();
                }
            }
        }

        public uint NumberVideoDecoderBuffers
        {
            get => _numberVideoDecoderBuffers;
            set
            {
                if (_numberVideoDecoderBuffers != value)
                {
                    _numberVideoDecoderBuffers = value;
                    OnPropertyChanged();
                }
            }
        }

        public uint NumberSwapChainBuffers
        {
            get => _numberSwapChainBuffers;
            set
            {
                if (_numberSwapChainBuffers != value)
                {
                    _numberSwapChainBuffers = value;
                    OnPropertyChanged();
                }
            }
        }

        // Not main thread

        // One Way Property; the View cannot change this property, only read it. We (MainViewModel) can change this property (_frame internally), and FrameChanged will be fired.
        public VideoDecoderFrame Frame
        {
            get => _frame;
        }

        // ALL commands are executed on the main thread

        public ICommand<CancelEventArgs> ClosingCommand { get; }
        public ICommand AppRunFinishedCommand { get; }

        public ICommand ToggleConnectCommand { get; }

        public ICommand SaveSettingsCommand { get; }

        // Mouse Commands
        public ICommand<ValueTuple<double, double>> MouseMovedCommand { get; }
        public ICommand<ValueTuple<double, double, C2CMouseButton>> MouseDownCommand { get; }
        public ICommand<ValueTuple<double, double, C2CMouseButton>> MouseUpCommand { get; }
        public ICommand<ValueTuple<double, double>> MouseScrollCommand { get; }

        // Keyboard Commands
        public ICommand<ValueTuple<C2CKeyboardIndependentKey, string>> KeyDownCommand { get; }
        public ICommand<ValueTuple<C2CKeyboardIndependentKey, string>> KeyUpCommand { get; }

        #endregion Properties

        public MainViewModel()
        {
            _receivedFrameCallback = ReceivedFrame;
            _threadExitedCallback = ThreadExited;
            _prepareVideoDecoderCallback = PrepareVideoDecoder;

            _c2cContext = new C2CContext(_receivedFrameCallback, _threadExitedCallback, _prepareVideoDecoderCallback);

            _disconnectionState = null;

            _isConnected = false;
            _connectionWindowShowing = false;

            _d3d11Params = null;
            _config = null;

            _isBasicSettingsExpanded = Properties.Settings.Default.IsBasicSettingsExpanded;
            _isAdvancedSettingsExpanded = Properties.Settings.Default.IsAdvancedSettingsExpanded;

            _host = Properties.Settings.Default.Host;
            _port = Properties.Settings.Default.Port;

            _initialWindowState = (WindowState)Properties.Settings.Default.InitialWindowState;
            _toggleFullscreenShortcut = (Keys)Properties.Settings.Default.ToggleFullscreenShortcut;

            _sendTimeout = Properties.Settings.Default.SendTimeout;
            _receiveTimeout = Properties.Settings.Default.ReceiveTimeout;

            _numberVideoDecoderBuffers = Properties.Settings.Default.NumberVideoDecoderBuffers;
            _numberSwapChainBuffers = Properties.Settings.Default.NumberSwapChainBuffers;

            _frame = new VideoDecoderFrame();

            ClosingCommand = new RelayCommand<CancelEventArgs>((_) => true, ClosingCommandExecute);
            AppRunFinishedCommand = new RelayCommand(() => true, AppRunFinishedCommandExecute);

            ToggleConnectCommand = new RelayCommand(() => true, ToggleConnectCommandExecute);
            SaveSettingsCommand = new RelayCommand(() => true, SaveSettingsCommandExecute);

            MouseMovedCommand = new RelayCommand<ValueTuple<double, double>>((_) => true, (t) => _c2cContext.MouseMoved(t.Item1, t.Item2));
            MouseDownCommand = new RelayCommand<ValueTuple<double, double, C2CMouseButton>>((_) => true, (t) => _c2cContext.MouseDown(t.Item1, t.Item2, t.Item3));
            MouseUpCommand = new RelayCommand<ValueTuple<double, double, C2CMouseButton>>((_) => true, (t) => _c2cContext.MouseUp(t.Item1, t.Item2, t.Item3));
            MouseScrollCommand = new RelayCommand<ValueTuple<double, double>>((_) => true, (t) => _c2cContext.MouseScroll(t.Item1, t.Item2));

            KeyDownCommand = new RelayCommand<ValueTuple<C2CKeyboardIndependentKey, string>>((_) => true, (t) => _c2cContext.KeyDown(t.Item1, t.Item2));
            KeyUpCommand = new RelayCommand<ValueTuple<C2CKeyboardIndependentKey, string>>((_) => true, (t) => _c2cContext.KeyUp(t.Item1, t.Item2));
        }

        private void ReceivedFrame(VideoDecoderFrame frame)
        {
            _frame = frame;
            FrameChanged?.Invoke(this, EventArgs.Empty);
        }

        private void ThreadExited()
        {
            // Nobody touches the _disconnectionState at this time
            Trace.Assert(_disconnectionState != null, "_disconnectionState was null in ThreadExited");

            App.Current.Dispatcher.BeginInvoke(new Action<DisconnectionState>((state) =>
            {
                if (state.IsCancelled)
                {
                    return;
                }

                string text = $"{(state.HasFirstThreadExited ? "Second" : "First")} thread unexpectedly exited!\nIt's recommended that you disconnect soon.";
                int threadNumber = state.HasFirstThreadExited ? 2 : 1;

                // Re-entry concerns; assign this to true so that when it comes back around, HasFirstThreadExited appears true
                state.HasFirstThreadExited = true;

                // This may allow re-entry
                MessageBoxRequested?.Invoke(this, new MessageBoxRequestedEventArgs(text, $"Error in Thread #{threadNumber}", MessageBoxIcon.Error, MessageBoxButtons.OK, MessageBoxResult.OK));
            }), _disconnectionState);
        }

        private VideoDecoderD3D11Parameters PrepareVideoDecoder(C2CInitializationConfigPacket configPacket)
        {
            VideoDecoderD3D11Parameters? d3d11Params = null;

            using (ManualResetEvent waitHandle = new(false))
            {
                App.Current.Dispatcher.BeginInvoke(new Action(() =>
                {
                    void Handler(object? sender, PropertyChangedEventArgs args)
                    {
                        if (args.PropertyName == nameof(D3D11Params))
                        {
                            PropertyChanged -= Handler;

                            d3d11Params = D3D11Params;
                            waitHandle.Set();
                        }
                    }

                    PropertyChanged += Handler;

                    Config = configPacket;
                    ConnectionWindowShowing = true;
                }));

                waitHandle.WaitOne();
            }

            Trace.Assert(d3d11Params != null, "d3d11Params is null");
            Trace.Assert(
                d3d11Params.Value.device != IntPtr.Zero &&
                d3d11Params.Value.deviceContext != IntPtr.Zero &&
                d3d11Params.Value.@lock != null &&
                d3d11Params.Value.unlock != null,
                "d3d11Params has invalid fields (some are zero)"
            );
            
            return d3d11Params.Value;
        }

        private void ClosingCommandExecute(CancelEventArgs args)
        {
            if (IsConnected)
            {
                MessageBoxRequestedEventArgs messageBoxArgs = new("Are you sure you want to terminate the connection and close exterioropenc2c?", "Confirm Close", MessageBoxIcon.Question, MessageBoxButtons.YesNoCancel, MessageBoxResult.Cancel);
                MessageBoxRequested?.Invoke(this, messageBoxArgs);

                if (messageBoxArgs.Result != MessageBoxResult.Yes)
                {
                    args.Cancel = true;
                    return;
                }

                ToggleConnectCommandExecute();
            }

            Trace.Assert(!IsConnected, "IsConnected is true even though we supposedly have disconnected already");

            // When our application closes, it's OK to always save these properties
            Properties.Settings.Default.IsBasicSettingsExpanded = IsBasicSettingsExpanded;
            Properties.Settings.Default.IsAdvancedSettingsExpanded = IsAdvancedSettingsExpanded;

            Properties.Settings.Default.Save();

            // It is important to note that the ConnectionWindow may not be fully closed even here, although it's in the process of closing
            // See comments in MainWindow.xaml.cs
        }

        private void AppRunFinishedCommandExecute()
        {
            _c2cContext.Dispose();
        }

        // TODO: There seems to be an issue sometimes when we connect to a host, and then physically press the Disconnect button (not X button), and then try reconnecting, the mouse input is completely broken.
        private void ToggleConnectCommandExecute()
        {
            if (_isConnected)
            {
                using C2CContextExitStatus exitStatus = _c2cContext.Disconnect();

                Trace.Assert(_disconnectionState != null, "_disconnectionState was null while disconnecting in ToggleConnectCommandExecute");

                // Prevent the current round of MessageBoxes from displaying, after Disconnect, in case they haven't already been shown
                _disconnectionState.IsCancelled = true;
                _disconnectionState = null;

                ConnectionWindowShowing = false;

                D3D11Params = null;
                Config = null;

                IsConnected = false;

                string message = exitStatus.GetMessage() ?? "No disconnection exit status";
                string caption = exitStatus.GetHasError() ? "Disconnected with error" : "Disconnected";
                MessageBoxIcon icon = exitStatus.GetHasError() ? MessageBoxIcon.Error : MessageBoxIcon.Information;

                MessageBoxRequested?.Invoke(this, new MessageBoxRequestedEventArgs(message, caption, icon, MessageBoxButtons.OK, MessageBoxResult.OK));
            }
            else
            {
                if (NumberSwapChainBuffers < 2 || NumberSwapChainBuffers > 16)
                {
                    MessageBoxRequested?.Invoke(this,
                        new MessageBoxRequestedEventArgs(
                            "The Number of Swap Chain Buffers cannot be less than 2, or greater than 16.",
                            "Invalid # of Swap Chain Buffers",
                            MessageBoxIcon.Error,
                            MessageBoxButtons.OK,
                            MessageBoxResult.OK
                        )
                    );

                    return;
                }

                if (NumberVideoDecoderBuffers < 1 || NumberVideoDecoderBuffers > 64)
                {
                    MessageBoxRequested?.Invoke(this,
                        new MessageBoxRequestedEventArgs(
                            "The Number of Video Decoder Buffers cannot be less than 1, or greater than 64.",
                            "Invalid # of Video Decoder Buffers",
                            MessageBoxIcon.Error,
                            MessageBoxButtons.OK,
                            MessageBoxResult.OK
                        )
                    );

                    return;
                }

                IsConnected = true;

                Trace.Assert(_disconnectionState == null, "_disconnectionState was not null while connecting in ToggleConnectCommandExecute");
                _disconnectionState = new DisconnectionState();

                TrySendWakeUpPackets();

                using C2CContextExitStatus exitStatus = _c2cContext.Connect(
                    _host,
                    _port,
                    new C2CNetworkClientConfig(SendTimeout, ReceiveTimeout),
                    new C2CVideoDecoderConfig(NumberVideoDecoderBuffers)
                );

                if (exitStatus.GetHasError())
                {
                    string text = exitStatus.GetMessage() ?? "Connection failed, but failed to get reason message";
                    const string caption = "Failed to connect";

                    MessageBoxRequested?.Invoke(this, new MessageBoxRequestedEventArgs(text, caption, MessageBoxIcon.Error, MessageBoxButtons.OK, MessageBoxResult.OK));

                    _disconnectionState = null;
                    IsConnected = false;
                }
            }
        }

        private void TrySendWakeUpPackets()
        {
            if (!SendWakePackets)
            {
                return;
            }

            if (!int.TryParse(WakeUpPort, out int port))
            {
                return;
            }

            if (!int.TryParse(MaxWakeUpTime, out int wakeUpTime))
            {
                return;
            }

            try
            {
                // Destroy the cts last

                using CancellationTokenSource cts = new();
                using Socket socket = new(SocketType.Stream, ProtocolType.Tcp);

                Task task = socket.ConnectAsync(Host, port, cts.Token).AsTask();

                if (task.Wait(wakeUpTime))
                {
                    // Task finished in time; initiate graceful Shutdown & Close now

                    Debug.WriteLine("Connection finished gracefully. Shutting down...");

                    socket.Shutdown(SocketShutdown.Both);
                    socket.Close();
                }
                else
                {
                    // Task took too long to Connect; just cancel it

                    Debug.WriteLine("Not connected within 500ms");

                    cts.Cancel();
                    task.Wait();
                }
            }
            catch (Exception e)
            {
                // Some weird unrecoverable error occurred; ignore
                // This will catch things like:
                // 1. If the user typed in an invalid max-timeout value (Wait throws, but the Task is still connecting)
                // 2. If the users max-timeout value is really big, say 50 seconds, but ConnectAsync's standard system time-out is only 30 seconds, so task.Wait throws an aggregate exception
                // In both of these cases, the socket could either be still Connecting or finished and threw
                // But we can just merely dispose the Socket and everything will be fine.

                Debug.WriteLine($"Caught an escaped Exception in TrySendWakeUpPackets: {e.Message}");
            }
        }

        private void SaveSettingsCommandExecute()
        {
            Properties.Settings.Default.Host = Host;
            Properties.Settings.Default.Port = Port;

            Properties.Settings.Default.InitialWindowState = (int)InitialWindowState;
            Properties.Settings.Default.ToggleFullscreenShortcut = (int)ToggleFullscreenShortcut;

            Properties.Settings.Default.SendTimeout = SendTimeout;
            Properties.Settings.Default.ReceiveTimeout = ReceiveTimeout;

            Properties.Settings.Default.NumberVideoDecoderBuffers = NumberVideoDecoderBuffers;
            Properties.Settings.Default.NumberSwapChainBuffers = NumberSwapChainBuffers;

            Properties.Settings.Default.Save();
        }

        private void OnPropertyChanged([CallerMemberName] string propertyName = "")
        {
            if (string.IsNullOrEmpty(propertyName))
            {
                throw new ArgumentException($"{nameof(propertyName)} was null or empty", nameof(propertyName));
            }
            
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
        }
    }
}
