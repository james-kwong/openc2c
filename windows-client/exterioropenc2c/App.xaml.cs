using System;
using System.Windows;

namespace exterioropenc2c
{
    /// <summary>
    /// Interaction logic for App.xaml
    /// </summary>
    public partial class App : Application
    {
        public event EventHandler? AppRunFinished;

        public static new App Current
        {
            get
            {
                if (Application.Current == null)
                {
                    return null;
                }

                return (App)Application.Current;
            }
        }

        [STAThread]
        public static void Main()
        {
            App app = new App();
            app.InitializeComponent();
            app.Run();

            app.AppRunFinished?.Invoke(app, EventArgs.Empty);
        }
    }
}
