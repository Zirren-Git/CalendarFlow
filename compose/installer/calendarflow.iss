; CalendarFlow Windows installer.
[Setup]
AppName=CalendarFlow
AppVersion=5.8.1
AppPublisher=CalendarFlow
DefaultDirName={autopf}\CalendarFlow
DefaultGroupName=CalendarFlow
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=CalendarFlow-windows-setup
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "..\desktopApp\build\install\desktopApp\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs
Source: "..\..\rust\target\release\flow_ffi.dll"; DestDir: "{app}"
Source: "CalendarFlow.bat"; DestDir: "{app}"

[Icons]
Name: "{group}\CalendarFlow"; Filename: "{app}\CalendarFlow.bat"
Name: "{autodesktop}\CalendarFlow"; Filename: "{app}\CalendarFlow.bat"

[Run]
Filename: "{app}\CalendarFlow.bat"; Description: "{cm:LaunchProgram,CalendarFlow}"; Flags: nowait postinstall skipifsilent