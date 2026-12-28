## 同看 1.8 Beta 2 · Windows x64

新增按品牌选模型和自动填写 ID。进入「API 设置」，选择 Comfly 或自定义站点，粘贴本站密钥，点击「读取本站模型」，选品牌和型号，最后点击「测试并启用」。Comfly 也可直接使用内置参考目录。新版区分常见的地址、认证、权限和额度错误。

更新前请关闭旧版，并导出重要笔记作为备份。直接覆盖安装即可，配置密钥仍仅当前会话有效。

[在线体验](https://zheng56.github.io/Tongkan/) · [使用说明](https://github.com/zheng56/Tongkan/blob/v1.8.0-beta.2/windows/README.md)

下载下方 **Tongkan-1.8.0-beta.2-win-x64-Setup.exe** ，适用于 Windows 10 2004 及以上和 Windows 11 x64。需要 .NET Framework 4.8 和 [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)。源代码压缩包无需下载。

- 选窗预览、暂停重选、手动截取重点和文字笔记，支持导出独立 HTML 图文文件。
- 接入自己的 OpenAI Chat Completions 兼容服务，提问、总结、提炼 Skill 或优化笔记。使用个人 API 额度，关闭应用后需要重新填写密钥。
- 语音输入后先核对再发送，可开启回复朗读。系统缺少中文语音组件时可使用 Win + H。
- 只处理文字和主动选择发送的画面，暂不转录视频声音。当前为未签名测试版，实际麦克风、屏幕共享和第三方模型还需要在真实电脑上试用。

下载后可用 PowerShell 的 `Get-FileHash .\Tongkan-1.8.0-beta.2-win-x64-Setup.exe` 与下方 SHA256SUMS.txt 核对。若系统策略禁止安装，请使用网页版。
