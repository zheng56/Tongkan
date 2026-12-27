$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
$work = Join-Path $PWD 'out'
$app = Join-Path $work 'app'
if (Test-Path $app) { throw "Use a clean out/app directory" }
New-Item -ItemType Directory -Path "$app\web" -Force | Out-Null
$version = '1.0.3650.58'
$uri = "https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/$version/microsoft.web.webview2.$version.nupkg"
Invoke-WebRequest -Uri $uri -OutFile "$work\sdk.zip"
$checksum = '911a472128c82ac8baa0c486c23342cc9dd6e7dc50d754e676726642ca065c60'
if ((Get-FileHash "$work\sdk.zip").Hash -ne $checksum) { throw 'WebView2 SDK checksum mismatch' }
Expand-Archive "$work\sdk.zip" "$work\sdk" -Force
Copy-Item "$work\sdk\lib\net462\Microsoft.Web.WebView2.Core.dll","$work\sdk\lib\net462\Microsoft.Web.WebView2.WinForms.dll","$work\sdk\runtimes\win-x64\native\WebView2Loader.dll","$work\sdk\LICENSE.txt","$work\sdk\NOTICE.txt" $app
Copy-Item docs\*.js,docs\*.html,docs\*.svg,docs\*.css "$app\web"
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$compiler = & $vswhere -latest -products '*' -find 'MSBuild\Current\Bin\Roslyn\csc.exe' | Select-Object -First 1
$framework = "${env:ProgramFiles(x86)}\Reference Assemblies\Microsoft\Framework\.NETFramework\v4.8"
$references = 'mscorlib','System','System.Core','System.Net.Http','System.Drawing','System.Windows.Forms','System.Web.Extensions','System.Speech','System.Xml'
$flags = $references | ForEach-Object { "/reference:$framework\$_.dll" }
& $compiler /nologo /noconfig /nostdlib /codepage:65001 /langversion:latest /target:winexe /optimize+ /platform:x64 /deterministic @flags "/reference:$app\Microsoft.Web.WebView2.Core.dll" "/reference:$app\Microsoft.Web.WebView2.WinForms.dll" "/out:$app\Tongkan.exe" windows\*.cs
if ($LASTEXITCODE) { throw 'Compile failed' }
$installer = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
if (!(Test-Path $installer)) { $installer = (Get-Command iscc.exe).Source }
& $installer /Qp windows\setup.iss
if ($LASTEXITCODE) { throw 'Setup build failed' }
