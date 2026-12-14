using System.Diagnostics;
using System.Windows;
using System.Windows.Interop;

namespace exterioropenc2c
{
    /// <summary>
    /// Interaction logic for MainWindow.xaml
    /// </summary>
    public partial class MainWindow : Window
    {
        private MainViewModel ViewModel => (MainViewModel)DataContext;

        private ConnectionWindow? _connectionWindow;

        public MainWindow()
        {
            InitializeComponent();

            Closing += MainWindow_Closing;
            App.Current.AppRunFinished += App_AppRunFinished;

            ViewModel.PropertyChanged += ViewModel_PropertyChanged;
            ViewModel.MessageBoxRequested += ViewModel_MessageBoxRequested;
        }

        private void MainWindow_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
        {
            ViewModel.ClosingCommand.Execute(e);
        }

        private void App_AppRunFinished(object? sender, System.EventArgs e)
        {
            ViewModel.AppRunFinishedCommand.Execute(null);
        }

        private void ViewModel_PropertyChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
        {
            switch (e.PropertyName)
            {
                case nameof(MainViewModel.ConnectionWindowShowing):
                    if (ViewModel.ConnectionWindowShowing && _connectionWindow == null)
                    {
                        OpenConnectionWindow();
                    }
                    else if (!ViewModel.ConnectionWindowShowing && _connectionWindow != null)
                    {
                        CloseConnectionWindow();
                    }
                    else
                    {
                        Debug.WriteLine("WARNING: ViewModel_PropertyChanged for MainViewModel.ConnectionWindowShowing is in an invalid state!");
                    }

                    break;
                default:
                    break;
            }
        }

        private void OpenConnectionWindow()
        {
            Debug.Assert(_connectionWindow == null, "_connectionWindow is not null in OpenConnectionWindow(); fix calling code");

            _connectionWindow = new ConnectionWindow(this, ViewModel);
            _connectionWindow.Run();

            // Done running

            _connectionWindow.Dispose();
            _connectionWindow = null;

            // _connectionWindow has finished closing and is disposed! Reenable the window
            IsEnabled = true;
            NativeMethods.EnableWindow(new WindowInteropHelper(this).Handle, true);

            // TODO: https://devblogs.microsoft.com/oldnewthing/20040227-00/?p=40463
            // https://devblogs.microsoft.com/oldnewthing/20050218-00/?p=36413
            // https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-enablewindow
            // All say to enable the window **before** destroying the dialog box. Do we though?
            // Perhaps we can just re-foreground the window as a workaround.

            // Also note that it is possible for EnableWindow to be called with IntPtr.Zero, because there's a chance that the ConnectionWindow closes after the Main Window
            // This may only occur if the Main Window was closing, and that trigerred a disconnection & thus the ConnectionWindow to close
            // However the Main Window closes first, and thus only after does the ConnectionWindow close
            // But EnableWindow(IntPtr.Zero, true) doesn't seem to do any harm :) TODO: Verify this claim.
            // The application will not finish closing until ALL windows are closed (per the Application.ShutdownMode default policy)
            // This shouldn't happen any other time because if Disconnect() is called normally, then ConnectionWindowShowing is set to false, but then the main window is disabled including the close buttons
        }

        private void CloseConnectionWindow()
        {
            Debug.Assert(_connectionWindow != null, "_connectionWindow is null in CloseConnectionWindow(); fix calling code");

            // Disables the current window like a MessageBox ShowDialog(): https://stackoverflow.com/a/5183623
            IsEnabled = false;
            NativeMethods.EnableWindow(new WindowInteropHelper(this).Handle, false); // Disable the entire window including the Close buttons

            // Set the close flag
            _connectionWindow.Close();
        }

        // // ----- NEW EDIT (June-4-2023) We don't have to do the weird thing where we continually BeginInvoke until the _connectionWindow has terminated.
        // // Because the window is fully disabled, we can just reenable it after Run() finishes. -----
        //private void CloseConnectionWindow()
        //{
        //    IntPtr hWnd = new WindowInteropHelper(this).Handle;

        //    // Disables the current window like a MessageBox ShowDialog(): https://stackoverflow.com/a/5183623
        //    IsEnabled = false;
        //    NativeMethods.EnableWindow(hWnd, false); // Disable the entire window including the Close buttons

        //    _connectionWindow.Close();

        //    // ----- Older logic (5/31/2023 8-10am approx.) -----
        //    // We have 2 options, when we have the requirement that IsConnected be true when we start allowing the user to do anything (or else it means we have to disable all controls with another flag):
        //    // Call DoEvents repeatedly
        //    // Let this EventHandler return, and signal a callback when _connectionWindow.Run() has finished

        //    // In the DoEvents scenario, because IsConnected is still true, all the buttons are disabled, and nothing can be changed like in ShowDialog()
        //    // Except.... For the Disconnect button, which is still enabled because IsConnected is true. So the user can press Disconnect again and bad things will happen.
        //    // Therefore, we need some way to disable the Disconnect button (and also label ConnectionWindowShowing as a property with re-entrance capabilities)

        //    // In the EventHandler scenario, our MainViewModel would listen for the FinishedClosingWindow handler, 
        //    // and when it fires, it would finally set IsConnected to false, re-enabling all of the controls
        //    // Except.... In the time after ConnectionWindowShowing = false returns, and the EventHandler is pending to be called,
        //    // while all the buttons on the screen are disabled due to IsConnected = true, the Disconnect button is still enabled
        //    // So the user can press Disconnect again and bad things will happen. Therefore, we need some way to disable the Disconnect button.

        //    // Either way, we need some way to disable the Disconnect button!
        //    // ----- End old logic -----

        //    // ----- NEW EDIT (5/31/2023 9.XX PM) - We decided to entirely disable the window (it's easier) -----

        //    // Repeatedly do events until the _connectionWindow is fully closed, run-loop terminated, and is disposed
        //    //while (_connectionWindow != null)
        //    //{
        //    //    // Not afraid of _connectionWindow being assigned to a new window, because we disabled this current window; no changes can occur like MessageBox.ShowDialog
        //    //    // Neither of the below calls work
        //    //    //_connectionWindow.DoEvents();
        //    //    //Application.Current.Dispatcher.BeginInvoke(System.Windows.Threading.DispatcherPriority.Background, new Action(() => { }));
        //    //}

        //    // ----- End NEW EDIT (5/31/2023 9.XX PM) -----

        //    // ----- NEW EDIT (5/31/2023 9.55PM) - Using DoEvents or anything similar will NOT cause Run() to finish. -----
        //    // The reason is that Run() is lets say, currently on WaitEvents(), where it has found an event (the Disconnect button press)
        //    // And now we're here. If we merely call DoEvents(), we become the ones waiting for new window events. The WaitEvents() call by the Run() loop
        //    // is still blocking, processing our code here. We HAVE to relenquish control to the caller, in order to unblock the WaitEvents() call by the Run() loop to finally fully terminate the window.

        //    void TryCompleteClosing()
        //    {
        //        // TODO: Why does Background priority work?
        //        // Relenquish control to the caller
        //        Application.Current.Dispatcher.BeginInvoke(System.Windows.Threading.DispatcherPriority.Background, new Action(() =>
        //        {
        //            // If the _connectionWindow is still not closed, try again
        //            // Not afraid of _connectionWindow being assigned to a new window, because we disabled this current window; no changes can occur like MessageBox.ShowDialog

        //            if (_connectionWindow != null)
        //            {
        //                TryCompleteClosing();
        //                return;
        //            }

        //            // _connectionWindow has finished closing and is disposed! Reenable the window
        //            IsEnabled = true;
        //            NativeMethods.EnableWindow(hWnd, true);

        //            // TODO: https://devblogs.microsoft.com/oldnewthing/20040227-00/?p=40463
        //            // https://devblogs.microsoft.com/oldnewthing/20050218-00/?p=36413
        //            // https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-enablewindow
        //            // All say to enable the window **before** destroying the dialog box. Do we though?
        //        }));
        //    }

        //    TryCompleteClosing();
        //}

        private void ViewModel_MessageBoxRequested(object? sender, MainViewModel.MessageBoxRequestedEventArgs e)
        {
            // Show a MessageBox
            System.Windows.MessageBoxResult result = MessageBox.Show(e.Text, e.Caption, (MessageBoxButton)e.Buttons, (MessageBoxImage)e.Icon, (System.Windows.MessageBoxResult)e.Result);

            // Capture the result and store it back into the event to return it
            e.Result = (MessageBoxResult)result;
        }
    }
}
