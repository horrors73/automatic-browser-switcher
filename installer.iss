; Inno Setup script. Build with:  ISCC.exe installer.iss
; Output: dist\AutomaticBrowserSwitcher-Setup.exe

[Setup]
AppId={{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}
AppName=Automatic Browser Switcher
AppVersion=1.3.0
AppPublisher=horrors73
AppPublisherURL=https://github.com/horrors73/automatic-browser-switcher
; Installs for the current user only, so no administrator rights are needed
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\AutomaticBrowserSwitcher
DisableDirPage=yes
DisableProgramGroupPage=yes
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.22000
LicenseFile=LICENSE
OutputDir=dist
OutputBaseFilename=AutomaticBrowserSwitcher-Setup
UninstallDisplayName=Automatic Browser Switcher
WizardStyle=modern

[Messages]
FinishedLabel=Switch Browser is installed.%n%nTo pin it to the taskbar, right-click the Switch Browser icon on your desktop, choose "Show more options", then "Pin to taskbar".
FinishedLabelNoIcons=Switch Browser is installed.

[Files]
Source: "Switch-Browser.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userdesktop}\Switch Browser"; Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -NoProfile -ExecutionPolicy RemoteSigned -File ""{app}\Switch-Browser.ps1"""; IconFilename: "{sys}\shell32.dll"; IconIndex: 238; Comment: "Toggle default browser: Brave / Chrome"
Name: "{userprograms}\Switch Browser"; Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -NoProfile -ExecutionPolicy RemoteSigned -File ""{app}\Switch-Browser.ps1"""; IconFilename: "{sys}\shell32.dll"; IconIndex: 238; Comment: "Toggle default browser: Brave / Chrome"

[Run]
Filename: "{win}\explorer.exe"; Parameters: "/select,""{userdesktop}\Switch Browser.lnk"""; Description: "Highlight the desktop icon so I can pin it"; Flags: postinstall nowait skipifsilent

[Code]
function InitializeSetup(): Boolean;
begin
  Result := RegKeyExists(HKLM, 'SOFTWARE\Clients\StartMenuInternet\Brave') and
            RegKeyExists(HKLM, 'SOFTWARE\Clients\StartMenuInternet\Google Chrome');
  if not Result then
    SuppressibleMsgBox('Brave and Google Chrome must both be installed for all users. Install them, then run this setup again.', mbError, MB_OK, IDOK);
end;

// Windows keeps its own copy of a pinned shortcut, which may still run an old location.
function HasOldPin(): Boolean;
var
  Found: TFindRec;
  Folder, Args, Target: String;
  Shell, Link: Variant;
begin
  Result := False;
  Folder := ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\');
  Target := Lowercase(ExpandConstant('{app}\Switch-Browser.ps1'));
  if FindFirst(Folder + '*.lnk', Found) then
  try
    Shell := CreateOleObject('WScript.Shell');
    repeat
      Link := Shell.CreateShortcut(Folder + Found.Name);
      Args := Link.Arguments;
      Args := Lowercase(Args);
      if (Pos('switch-browser.ps1', Args) > 0) and (Pos(Target, Args) = 0) then
        Result := True;
    until not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and HasOldPin() then
  begin
    Log('Old pinned shortcut found');
    SuppressibleMsgBox('Your taskbar icon still runs an older copy.' + #13#10 + #13#10 +
      'Right-click it, choose "Unpin from taskbar", then pin the new Switch Browser icon.', mbInformation, MB_OK, IDOK);
  end;
end;
