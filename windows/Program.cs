using System;
using System.Reflection;
using System.Windows.Forms;
using System.Runtime.InteropServices;
[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8")]
[assembly: AssemblyVersion("1.8.0.2")]
[assembly: AssemblyProduct("同看")]
[assembly: AssemblyDescription("同看 · 视频学习助手")]
internal static class Program
{
    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    private const int PerMonitorAwareV2 = -4;
    [STAThread]
    private static int Main(string[] args)
    {
        SetProcessDpiAwarenessContext(new IntPtr(PerMonitorAwareV2));
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        bool check = Array.IndexOf(args, "--smoke-test") >= 0;
        using (var window = new StudyWindow(check))
        {
            Application.Run(window);
            return window.ExitCode;
        }
    }
}
