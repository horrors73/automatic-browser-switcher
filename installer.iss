; Inno Setup script. Build with:  ISCC.exe installer.iss
; Output: dist\AutomaticBrowserSwitcher-Setup.exe

#ifndef AppVer
  #define AppVer "1.7.0"
#endif

[Setup]
AppId={{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}
AppName=Automatic Browser Switcher
AppVersion={#AppVer}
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
FinishedLabel=Switch Browser is installed. An existing taskbar icon has been updated.%n%nIf you have not pinned it yet , right-click the Switch Browser icon on your desktop, choose "Show more options", then "Pin to taskbar".
FinishedLabelNoIcons=Switch Browser is installed.

[Files]
Source: "Switch-Browser.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "Update.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "Banner.ps1"; DestDir: "{app}"; Flags: ignoreversion
; Public keys for checking updates (create with tools\New-SigningKeys.ps1)
Source: "update-keys.json"; DestDir: "{app}"; Flags: ignoreversion
Source: "LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userdesktop}\Switch Browser"; Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -NoProfile -ExecutionPolicy RemoteSigned -File ""{app}\Switch-Browser.ps1"""; IconFilename: "{sys}\shell32.dll"; IconIndex: 238; Comment: "Toggle default browser: Brave / Chrome"
Name: "{userprograms}\Switch Browser"; Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -NoProfile -ExecutionPolicy RemoteSigned -File ""{app}\Switch-Browser.ps1"""; IconFilename: "{sys}\shell32.dll"; IconIndex: 238; Comment: "Toggle default browser: Brave / Chrome"

[UninstallDelete]
; The icons that the script generates
Type: filesandordirs; Name: "{localappdata}\AutomaticBrowserSwitcher"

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

// Windows keeps its own copy of a pinned shortcut. Point any older Switch Browser pin
// at this installation, so that nobody has to unpin and pin again.
procedure UpdatePins();
var
  Found: TFindRec;
  Folder, Args, NewArgs: String;
  Shell, Link: Variant;
begin
  Folder := ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\');
  NewArgs := ExpandConstant('--headless "{sys}\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "{app}\Switch-Browser.ps1"');
  if FindFirst(Folder + '*.lnk', Found) then
  try
    Shell := CreateOleObject('WScript.Shell');
    repeat
      try
        Link := Shell.CreateShortcut(Folder + Found.Name);
        Args := Link.Arguments;
        if Pos('switch-browser.ps1', Lowercase(Args)) > 0 then
        begin
          Link.TargetPath := ExpandConstant('{sys}\conhost.exe');
          Link.Arguments := NewArgs;
          Link.Save();
          Log('Updated pinned shortcut: ' + Found.Name);
        end;
      except
        Log('Could not update pinned shortcut ' + Found.Name + ': ' + GetExceptionMessage);
      end;
    until not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

// Draws the icon for the current default browser on the pin and the new shortcuts.
procedure UpdateIcon();
var
  Code: Integer;
begin
  if Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      ExpandConstant('-NoProfile -ExecutionPolicy RemoteSigned -File "{app}\Switch-Browser.ps1" -UpdateIcon'),
      '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Log('Icon update exit code: ' + IntToStr(Code))
  else
    Log('Could not start the icon update.');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    UpdatePins();
    UpdateIcon();
  end;
end;
