using System;

using Screen = System.Windows.Forms.Screen;
using Rectangle = Silk.NET.Maths.Rectangle<int>;

namespace exterioropenc2c
{
    public class NativeScreen
    {
        private readonly Screen _screen;

        public Rectangle Bounds => FormsRectToSilk(_screen.Bounds);
        public Rectangle WorkingArea => FormsRectToSilk(_screen.WorkingArea);

        public NativeScreen(Screen screen)
        {
            _screen = screen;
        }

        public static NativeScreen FromGlfw(Silk.NET.Windowing.IWindow window)
        {
            Silk.NET.Core.Contexts.INativeWindow? nativeWindow = window.Native;
            if (nativeWindow == null)
            {
                throw new ArgumentException("window.Native is null");
            }

            var win32 = nativeWindow.Win32;
            if (!win32.HasValue)
            {
                throw new ArgumentException("window.Native.Win32 is null");
            }

            nint hwnd = win32.Value.Hwnd;

            return FromHwnd(hwnd);
        }

        public static NativeScreen FromWpf(System.Windows.Window window)
        {
            System.Windows.Interop.WindowInteropHelper windowInterop = new(window);
            return FromHwnd(windowInterop.Handle);
        }

        public static NativeScreen FromHwnd(nint hwnd)
        {
            Screen screen = Screen.FromHandle(hwnd);
            return new NativeScreen(screen);
        }

        private static Rectangle FormsRectToSilk(System.Drawing.Rectangle formsRect)
        {
            return new Rectangle(formsRect.X, formsRect.Y, formsRect.Width, formsRect.Height);
        }
    }
}
