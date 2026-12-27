[Setup]
AppId=TongkanDesktop
AppName=同看
AppVersion=1.8.0-beta.1
AppPublisher=Tongkan
AppPublisherURL=https://github.com/zheng56/Tongkan
DefaultDirName={localappdata}\Programs\Tongkan
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\Tongkan.exe
OutputDir=..\out
OutputBaseFilename=Tongkan-1.8.0-beta.1-win-x64-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
[Files]
Source: "..\out\app\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
[Icons]
Name: "{userprograms}\同看"; Filename: "{app}\Tongkan.exe"
Name: "{userdesktop}\同看"; Filename: "{app}\Tongkan.exe"
[Run]
Filename: "{app}\Tongkan.exe"; Description: "启动同看"; Flags: postinstall nowait skipifsilent
