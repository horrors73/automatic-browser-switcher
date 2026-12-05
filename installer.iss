; Inno Setup script. Build with:  ISCC.exe installer.iss
; Output: dist\AutomaticBrowserSwitcher-Setup.exe

#ifndef AppVer
  #define AppVer "1.8.3"
#endif
; The name of this release, shown in the setup file's properties. Set it with AppVer;
; leave it empty for a release without a name.
#define ReleaseName ""
#if ReleaseName == ""
  #define ReleaseLabel AppVer
#else
  #define ReleaseLabel AppVer + " " + ReleaseName
#endif
; Raise this when setup\TERMS.txt changes, so that people are shown the new text.
#define TermsVersion "2"
; /DPreview builds a setup for looking at the pages: it installs into its own folder and
; touches no shortcuts, pins, registry entries or settings. Never publish such a build.

[Setup]
#ifdef Preview
AppId=AutomaticBrowserSwitcherPreview
Uninstallable=no
#else
AppId={{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}
#endif
AppName=Automatic Browser Switcher
AppVersion={#AppVer}
AppPublisher=horrors73
AppPublisherURL=https://github.com/horrors73/automatic-browser-switcher
; What Windows shows under Properties > Details of the setup file
VersionInfoVersion={#AppVer}
VersionInfoDescription=Automatic Browser Switcher {#ReleaseLabel} Setup
VersionInfoProductName=Automatic Browser Switcher
VersionInfoProductTextVersion={#ReleaseLabel}
; Installs for the current user only, so no administrator rights are needed
PrivilegesRequired=lowest
#ifdef Preview
DefaultDirName={localappdata}\Temp\BrowserSwitcherPreview
#else
DefaultDirName={localappdata}\Programs\AutomaticBrowserSwitcher
#endif
DisableDirPage=yes
DisableProgramGroupPage=yes
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.22000
LicenseFile=setup\TERMS.txt
DisableWelcomePage=no
DisableReadyPage=yes
; Dark, in the colours of the notification
WizardStyle=modern dark
WizardBackColor=#121826
WizardImageBackColor=#121826
WizardSmallImageBackColor=#121826
SetupIconFile=setup\app.ico
WizardImageFile=setup\side.png
WizardSmallImageFile=setup\small.png
UninstallDisplayIcon={app}\app.ico
OutputDir=dist
OutputBaseFilename=AutomaticBrowserSwitcher-Setup
UninstallDisplayName=Automatic Browser Switcher

[Messages]
SetupWindowTitle=Switch Browser Setup
WizardLicense=Privacy, security and terms
LicenseLabel=Please read this before installing.
LicenseLabel3=What the app does, what it keeps, how updates are protected, and the terms of use.
LicenseAccepted=I &accept these terms
LicenseNotAccepted=I &do not accept
FinishedHeadingLabel=Switch Browser is ready

[Files]
Source: "Switch-Browser.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "Update.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "Banner.ps1"; DestDir: "{app}"; Flags: ignoreversion
; Public keys for checking updates (create with tools\New-SigningKeys.ps1)
Source: "update-keys.json"; DestDir: "{app}"; Flags: ignoreversion
Source: "LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "setup\TERMS.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "setup\app.ico"; DestDir: "{app}"; Flags: ignoreversion

#ifndef Preview
[Registry]
; Remembers which terms were accepted on screen (not set by silent updates).
Root: HKCU; Subkey: "Software\AutomaticBrowserSwitcher"; ValueType: string; ValueName: "TermsAccepted"; ValueData: "{#TermsVersion}"; Flags: uninsdeletekey; Check: ShownToUser
#endif

#ifndef Preview
[Icons]
Name: "{userdesktop}\Switch Browser"; Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -NoProfile -ExecutionPolicy RemoteSigned -File ""{app}\Switch-Browser.ps1"""; IconFilename: "{sys}\shell32.dll"; IconIndex: 238; Comment: "Toggle default browser: Brave / Chrome"
Name: "{userprograms}\Switch Browser"; Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -NoProfile -ExecutionPolicy RemoteSigned -File ""{app}\Switch-Browser.ps1"""; IconFilename: "{sys}\shell32.dll"; IconIndex: 238; Comment: "Toggle default browser: Brave / Chrome"

#endif

[UninstallDelete]
; The icons that the script generates
Type: filesandordirs; Name: "{localappdata}\AutomaticBrowserSwitcher"

[Run]
Filename: "{win}\explorer.exe"; Parameters: "/select,""{userdesktop}\Switch Browser.lnk"""; Description: "Highlight the desktop icon so I can pin it"; Flags: postinstall nowait skipifsilent; Check: NotPinned

[Code]
var
  InstalledVersion: String;
  Pinned: Boolean;
  HowToPage: TOutputMsgWizardPage;

function ShownToUser(): Boolean;
begin
  Result := not WizardSilent();
end;

function NotPinned(): Boolean;
begin
  Result := not Pinned;
end;

// Is a Switch Browser button already on the taskbar?
function FindPin(): Boolean;
var
  Found: TFindRec;
  Folder: String;
  Shell, Link: Variant;
  Args: String;
begin
  Result := False;
  Folder := ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\');
  if FindFirst(Folder + '*.lnk', Found) then
  try
    Shell := CreateOleObject('WScript.Shell');
    repeat
      try
        Link := Shell.CreateShortcut(Folder + Found.Name);
        Args := Link.Arguments;
        if Pos('switch-browser.ps1', Lowercase(Args)) > 0 then
          Result := True;
      except
        Log('Could not read shortcut ' + Found.Name);
      end;
    until Result or not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

procedure ReadState();
begin
  InstalledVersion := '';
#ifdef PreviewFresh
  Pinned := False;
#else
  RegQueryStringValue(HKCU, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}_is1', 'DisplayVersion', InstalledVersion);
  Pinned := FindPin();
#endif
end;

// Replaces the built-in pictures with the switcher's icons, drawn from this PC's browsers.
procedure UseOwnArt();
var
  Code: Integer;
  Folder: String;
begin
  try
    ExtractTemporaryFile('Switch-Browser.ps1');
    ExtractTemporaryFile('Banner.ps1');   // the script loads it
    Folder := ExpandConstant('{tmp}');
    if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
        '-NoProfile -ExecutionPolicy RemoteSigned -File "' + Folder + '\Switch-Browser.ps1" -SetupArt "' + Folder + '"',
        '', SW_HIDE, ewWaitUntilTerminated, Code) then
      Exit;
    Log('Setup pictures: exit code ' + IntToStr(Code) + ', drawn ' + IntToStr(Ord(FileExists(Folder + '\side.bmp'))));
    if FileExists(Folder + '\side.bmp') then
    begin
      WizardForm.WizardBitmapImage.Bitmap.LoadFromFile(Folder + '\side.bmp');
      WizardForm.WizardBitmapImage2.Bitmap.LoadFromFile(Folder + '\side.bmp');
    end;
    if FileExists(Folder + '\small.bmp') then
      WizardForm.WizardSmallBitmapImage.Bitmap.LoadFromFile(Folder + '\small.bmp');
  except
    Log('Using the built-in pictures: ' + GetExceptionMessage);
  end;
end;

procedure InitializeWizard();
begin
  ReadState();
  HowToPage := CreateOutputMsgPage(wpLicense, 'How to use it', 'Three things to know',
    '1.  Pin it. After setup, right-click the Switch Browser icon on your desktop, choose "Show more options", then "Pin to taskbar".' + #13#10#13#10 +
    '2.  Click it to switch. Brave becomes Chrome, Chrome becomes Brave. Wait for "... is default" before typing.' + #13#10#13#10 +
    '3.  Read the icon. It shows which browser is your default right now.' + #13#10#13#10#13#10 +
    'If a click does nothing after a few seconds, click again.');

  if InstalledVersion = '' then
  begin
    WizardForm.WelcomeLabel1.Caption := 'One click between Brave and Chrome';
    WizardForm.WelcomeLabel2.Caption := 'Switch Browser puts a button on your taskbar that changes your default browser.' + #13#10#13#10 +
      'Setup installs version {#AppVer} for your account only. No administrator rights needed.';
  end
  else if InstalledVersion = '{#AppVer}' then
  begin
    WizardForm.WelcomeLabel1.Caption := 'Switch Browser is already installed';
    WizardForm.WelcomeLabel2.Caption := 'Version ' + InstalledVersion + ' is on this PC. Continue to repair it, or cancel to leave it as it is.';
  end
  else
  begin
    WizardForm.WelcomeLabel1.Caption := 'Update Switch Browser';
    WizardForm.WelcomeLabel2.Caption := 'Version ' + InstalledVersion + ' is on this PC. This updates it to {#AppVer}.';
  end;
  if (InstalledVersion <> '') and Pinned then
    WizardForm.WelcomeLabel2.Caption := WizardForm.WelcomeLabel2.Caption + #13#10#13#10 + 'Your taskbar button stays where it is.';

  if not WizardSilent() then
    UseOwnArt();
end;

// Do not repeat what the user has already seen or done.
function ShouldSkipPage(PageID: Integer): Boolean;
var
  Accepted: String;
begin
  Result := False;
  if PageID = wpLicense then
  begin
#ifndef PreviewFresh
    Result := RegQueryStringValue(HKCU, 'Software\AutomaticBrowserSwitcher', 'TermsAccepted', Accepted) and (Accepted = '{#TermsVersion}');
#endif
  end
  else if PageID = HowToPage.ID then
    Result := (InstalledVersion <> '') or Pinned;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpFinished then
  begin
    if Pinned then
      WizardForm.FinishedLabel.Caption := 'Your taskbar button is already pinned. Click it to switch browsers.'
    else
      WizardForm.FinishedLabel.Caption := 'One last step: right-click the Switch Browser icon on your desktop, choose "Show more options", then "Pin to taskbar".';
  end;
end;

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
#ifndef Preview
  if CurStep = ssPostInstall then
  begin
    UpdatePins();
    UpdateIcon();
  end;
#endif
end;
