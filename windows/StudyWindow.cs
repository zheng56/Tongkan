using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

internal sealed class StudyWindow : Form
{
    private const string Host = "tongkan.local";
    private const string Page = "https://" + Host + "/index.html";
    private const int MaxMessage = 16000000;
    private readonly JavaScriptSerializer json = new JavaScriptSerializer {MaxJsonLength = MaxMessage};
    private readonly WebView2 view = new WebView2 {Dock = DockStyle.Fill};
    private readonly ChatClient client = new ChatClient();
    private readonly Voice voice = new Voice();
    private readonly bool check;
    internal int ExitCode { get; private set; }

    internal StudyWindow(bool smokeTest)
    {
        check = smokeTest;
        ExitCode = check ? 1 : 0;
        Text = "同看 · 视频学习助手";
        Size = new Size(1260, 900);
        MinimumSize = new Size(780, 580);
        StartPosition = FormStartPosition.CenterScreen;
        Controls.Add(view);
        Shown += Initialize;
        FormClosed += (sender, args) => { client.Dispose(); voice.Dispose(); };
    }

    private async void Initialize(object sender, EventArgs args)
    {
        try
        {
            var data = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            var profile = Path.Combine(data, "Tongkan", check ? "TestProfile" : "Profile");
            var environment = await CoreWebView2Environment.CreateAsync(null, profile);
            await view.EnsureCoreWebView2Async(environment);
            var core = view.CoreWebView2;
            core.Settings.IsPasswordAutosaveEnabled = false;
            core.Settings.IsGeneralAutofillEnabled = false;
            core.Settings.AreDevToolsEnabled = false;
            core.SetVirtualHostNameToFolderMapping(Host, Path.Combine(Application.StartupPath,"web"),
                CoreWebView2HostResourceAccessKind.Deny);
            core.NavigationStarting += (s,e) => e.Cancel = e.Uri != Page;
            core.NewWindowRequested += (s,e) => e.Handled = true;
            core.WebMessageReceived += MessageFromPage;
            if (check) core.NavigationCompleted += SmokeTest;
            core.Navigate(Page);
        }
        catch (Exception error)
        {
            ExitCode = 2;
            if (!check) MessageBox.Show("启动失败，请检查 Microsoft Edge WebView2 运行时。\n" + error.GetType().Name,"同看");
            Close();
        }
    }

    private async void SmokeTest(object sender, CoreWebView2NavigationCompletedEventArgs args)
    {
        const string verify = "document.querySelector('#edition')?.textContent==='Windows' && " +
            "!!document.querySelector('#messages p') && typeof navigator.mediaDevices?.getDisplayMedia==='function'";
        try
        {
            if (args.IsSuccess && await view.CoreWebView2.ExecuteScriptAsync(verify) == "true") ExitCode = 0;
        }
        catch (Exception error) { System.Diagnostics.Trace.WriteLine(error.GetType().Name); }
        finally { Close(); }
    }

    private async void MessageFromPage(object sender, CoreWebView2WebMessageReceivedEventArgs args)
    {
        if (args.Source != Page || view.Source.AbsoluteUri != Page) return;
        string id = "", action = "";
        try
        {
            var msg = json.Deserialize<Dictionary<string,string>>(args.WebMessageAsJson);
            msg.TryGetValue("id", out id);
            action = msg["action"];
            switch (action)
            {
                case "chat":
                    Reply(id, await client.SendAsync(msg["url"],msg["key"],msg["body"])); break;
                case "cancel": client.Cancel(); break;
                case "dictate": Reply(id,new { text = await voice.DictateAsync() }); break;
                case "stopVoice": voice.Stop(); break;
                case "speak": voice.Speak(msg["text"]); break;
            }
        }
        catch (Exception error)
        {
            System.Diagnostics.Trace.WriteLine(error.GetType().Name);
            var reason = action == "chat" ? "连接失败或超时，请检查接口和网络。" :
                "请检查麦克风和 Windows 中文语音包，或在输入框用 Win + H。";
            Reply(id,new { error = reason });
        }
    }
    private void Reply(string id, object result)
    {
        if (IsDisposed || view.IsDisposed || view.CoreWebView2 == null) return;
        view.CoreWebView2.PostWebMessageAsJson(json.Serialize(new { id, result }));
    }
}
