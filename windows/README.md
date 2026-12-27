# 同看 Windows 与网页体验版 · 1.8 Beta 1

[打开网页版](https://zheng56.github.io/Tongkan/) · [下载 Windows 安装包](https://github.com/zheng56/Tongkan/releases)

Windows 10 2004（系统版本 19041）以上或 Windows 11，x64，需 .NET Framework 4.8 和 [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)。安装程序面向当前用户创建桌面和开始菜单快捷方式。此测试版未做商业代码签名，下载后请比对同一发布页的 SHA256SUMS.txt。若系统策略不允许安装，可先使用网页版。

1. 在电脑上打开同看。网页推荐新版 Chrome 或 Edge。填入标题，按需手工添加视频链接。
2. 点击「选择窗口」，只共享所需窗口。预览就绪后点「截取重点」，可以在每张图旁补充文字。暂停后可重新选窗，结束停止共享。计时表示本次学习时长，不等于原片进度。
3. 问答前打开「API 设置」，填可信服务商的 HTTPS 地址、聊天模型 ID 和自己的 API 密钥，点「测试并启用」。支持 OpenAI Chat Completions 兼容服务，不强制 temperature。关闭或刷新后密钥失效。测试会发送一个简短问题，按服务商计费。浏览器需要服务商允许网页跨域，桌面版由本机发起请求。
4. 直接打字、粘贴字幕或点「语音输入」。听写文字可修改，点发送后才交给模型。Windows 使用系统中文识别器和语音，若不可用可在提问框按 Win + H。网页听写依赖浏览器支持，可能通过浏览器厂商的服务处理。可勾选「朗读回复」。
5. 点「总结重点」「提炼 Skill」或「优化笔记」。模型只收到当前提问、部分笔记与近期对话。勾选发送关键帧后，才会附上截图（最多四张），需视觉模型并可能增加费用。不要分享包含隐私信息的窗口。首版不采集视频声音，不自动转录整段视频，也不提供电脑控制。
6. 笔记保存在当前浏览器或桌面 WebView2 配置的 IndexedDB。安装版数据目录为 `%LOCALAPPDATA%\Tongkan\Profile`。可在笔记库删除单条笔记。卸载保留笔记，清除浏览器数据会导致笔记丢失。请定期导出 HTML 图文文件。不同浏览器和设备之间不会同步。

## 构建

从干净的仓库根目录，在具备 VS 2022 Build Tools（Roslyn、.NET Framework 4.8 targeting pack）、Inno Setup 6、PowerShell 7 和 Node.js 22+ 的 Windows x64 环境运行下列命令。

```powershell
node --test tests/windows/core.test.mjs tests/player.test.js
./windows/build.ps1
```

输出位于 `out`。脚本使用固定版本和校验值的 Microsoft WebView2 SDK，通过系统 WebView2 复用网页界面，不随安装包另带 Chromium。SDK 授权与声明随包附上。GitHub Actions 仅在干净的 Windows 环境执行 `tests/windows/setup.ps1`，它会真实安装、检查界面加载和采集 API 是否存在并卸载。实际麦克风、共享窗口及第三方模型仍需真机交互测试。

网页静态资源位于 `docs/`，可在本地用 `python3 -m http.server 8080 --directory docs --bind 127.0.0.1` 启动并访问 http://127.0.0.1:8080/ 。正式环境需要 HTTPS。

发布由维护者手动触发 Windows desktop 工作流并选择 publish。仅主仓库的 main 分支可在构建和安装验证通过后发布预发行版。新版本需同步更新安装脚本及工作流的版本号，保留已有发布记录。
