; Inno Setup script. Build with:  ISCC.exe installer.iss
; Output: dist\AutomaticBrowserSwitcher-Setup.exe

#ifndef AppVer
  #define AppVer "2.0.0"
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
#define TermsVersion "3"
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
; Installs for the current user only. Admin permission is asked once, only for the browser
; policies (SwitchBrowser.exe --quiet-browsers-on), and the setup carries on without it.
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
; Built by src\build.ps1
Source: "dist\SwitchBrowser.exe"; DestDir: "{app}"; Flags: ignoreversion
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
Name: "{userdesktop}\Switch Browser"; Filename: "{app}\SwitchBrowser.exe"; Parameters: "--toggle"; IconFilename: "{app}\app.ico"; Comment: "Switch between Brave and Chrome"
Name: "{userprograms}\Switch Browser"; Filename: "{app}\SwitchBrowser.exe"; Parameters: "--toggle"; IconFilename: "{app}\app.ico"; Comment: "Switch between Brave and Chrome"
Name: "{userprograms}\Switch Browser Settings"; Filename: "{app}\SwitchBrowser.exe"; Parameters: "--settings"; IconFilename: "{app}\app.ico"; Comment: "Settings for Switch Browser"

#endif

[UninstallDelete]
; The icons that the script generates
Type: filesandordirs; Name: "{localappdata}\AutomaticBrowserSwitcher"

[Run]
#ifndef Preview
; A new install: Windows Settings opens on Switch Browser's page, to press "Set default".
Filename: "{app}\SwitchBrowser.exe"; Parameters: "--set-up"; Flags: nowait skipifsilent; Check: IsFresh

#endif
Filename: "{win}\explorer.exe"; Parameters: "/select,""{userdesktop}\Switch Browser.lnk"""; Description: "Highlight the desktop icon so I can pin it"; Flags: postinstall nowait skipifsilent; Check: NotPinned

#ifndef Preview
[UninstallRun]
; Before the files go: removes the browser policies, hands the default back to the
; switched-on browser if Switch Browser is the default, and unregisters.
Filename: "{app}\SwitchBrowser.exe"; Parameters: "--uninstall"; RunOnceId: "SwitchBrowserUninstall"; Flags: waituntilterminated
#endif

[Code]
var
  InstalledVersion: String;
  Pinned: Boolean;
  HowToPage: TOutputMsgWizardPage;
  WorksPage: TWizardPage;

function ShownToUser(): Boolean;
begin
  Result := not WizardSilent();
end;

function NotPinned(): Boolean;
begin
  Result := not Pinned;
end;

function IsFresh(): Boolean;
begin
  Result := InstalledVersion = '';
end;

function FromVersion1(): Boolean;
begin
  Result := Copy(InstalledVersion, 1, 2) = '1.';
end;

// A pinned or other shortcut that runs Switch Browser, old (the script) or new (the program).
function IsSwitchLink(Link: Variant): Boolean;
var
  Args, Target: String;
begin
  Args := Link.Arguments;
  Target := Link.TargetPath;
  Result := (Pos('switch-browser.ps1', Lowercase(Args)) > 0) or
            (Pos('\switchbrowser.exe', Lowercase(Target)) > 0);
end;

// Is a Switch Browser button already on the taskbar?
function FindPin(): Boolean;
var
  Found: TFindRec;
  Folder: String;
  Shell, Link: Variant;
begin
  Result := False;
  Folder := ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\');
  if FindFirst(Folder + '*.lnk', Found) then
  try
    Shell := CreateOleObject('WScript.Shell');
    repeat
      try
        Link := Shell.CreateShortcut(Folder + Found.Name);
        if IsSwitchLink(Link) then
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

// One block of text on a page, at Top.
function AddText(Page: TWizardPage; Top: Integer; Left: Integer; Text: String; Bold: Boolean; Glyph: Boolean): TNewStaticText;
begin
  Result := TNewStaticText.Create(Page);
  Result.Parent := Page.Surface;
  Result.Left := Left;
  Result.Top := Top;
  Result.AutoSize := False;
  Result.WordWrap := True;
  Result.Width := Page.SurfaceWidth - Left;
  if Glyph then
  begin
    Result.Font.Name := 'Segoe Fluent Icons';
    Result.Font.Size := 11;
    Result.Width := ScaleX(20);
  end;
  if Bold then
    Result.Font.Style := [fsBold];
  Result.Caption := Text;
  Result.AutoSize := True;
end;

// How Switch Browser works: stated, not chosen. Shown for a new install and an update from 1.x.
procedure MakeWorksPage();
var
  Top, Indent: Integer;
  Line: TNewStaticText;
begin
  WorksPage := CreateCustomPage(wpLicense, 'How Switch Browser works', 'Two things to know before installing.');
  Indent := ScaleX(26);
  Top := 0;
  AddText(WorksPage, Top, 0, #$E946, False, True);
  Line := AddText(WorksPage, Top, Indent, 'Fast switching', True, False);
  Top := Line.Top + Line.Height + ScaleY(4);
  Line := AddText(WorksPage, Top, Indent,
    'Switch Browser becomes your default browser and passes each link straight to Brave or Chrome, so switching takes 0.1 s ' +
    'without opening Windows Settings each time. Links are never saved or sent. After setup, Windows Settings opens once: ' +
    'press "Set default" for Switch Browser.', False, False);
  Top := Line.Top + Line.Height + ScaleY(18);
  AddText(WorksPage, Top, 0, #$E946, False, True);
  Line := AddText(WorksPage, Top, Indent, 'Browsers won''t ask to be your default', True, False);
  Top := Line.Top + Line.Height + ScaleY(4);
  Line := AddText(WorksPage, Top, Indent,
    'Switch Browser stops Brave, Chrome, Edge and Firefox asking to be your default browser. They will show ' +
    '"Managed by your organization". This is removed when you uninstall Switch Browser.', False, False);
  Top := Line.Top + Line.Height + ScaleY(14);
  Line := AddText(WorksPage, Top, Indent, #$EA18, False, True);
  Line.Font.Color := $05BCFB;
  AddText(WorksPage, Top, Indent + ScaleX(24),
    'Windows asks for admin permission once for this. If you say no, Switch Browser still installs; the browsers just keep asking.', False, False);
end;

procedure InitializeWizard();
begin
  ReadState();
  HowToPage := CreateOutputMsgPage(wpLicense, 'How to use it', 'Three things to know',
    '1.  Pin it. After setup, right-click the Switch Browser icon on your desktop, choose "Show more options", then "Pin to taskbar".' + #13#10#13#10 +
    '2.  Click it to switch. Brave becomes Chrome, Chrome becomes Brave. With fast switching set up, it takes about 0.1 s.' + #13#10#13#10 +
    '3.  Read the icon. It shows which browser is switched on right now.' + #13#10#13#10#13#10 +
    'Click the notification for Settings.');
  MakeWorksPage();

  if InstalledVersion = '' then
  begin
    WizardForm.WelcomeLabel1.Caption := 'One click between Brave and Chrome';
    WizardForm.WelcomeLabel2.Caption := 'Switch Browser puts a button on your taskbar that switches between Brave and Chrome.' + #13#10#13#10 +
      'Setup installs version {#AppVer} for your account only.';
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
    Result := (InstalledVersion <> '') or Pinned
  else if PageID = WorksPage.ID then
    Result := not (IsFresh() or FromVersion1());
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpFinished then
  begin
    if Pinned then
      WizardForm.FinishedLabel.Caption := 'Your taskbar button is already pinned. Click it to switch browsers.'
    else
      WizardForm.FinishedLabel.Caption := 'One last step: right-click the Switch Browser icon on your desktop, choose "Show more options", then "Pin to taskbar".';
    if IsFresh() then
      WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 +
        'For fast switching, press "Set default" for Switch Browser in the Windows Settings page that opened.';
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
  Folder, NewArgs: String;
  Shell, Link: Variant;
begin
  Folder := ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\');
  NewArgs := '--toggle';
  if FindFirst(Folder + '*.lnk', Found) then
  try
    Shell := CreateOleObject('WScript.Shell');
    repeat
      try
        Link := Shell.CreateShortcut(Folder + Found.Name);
        if IsSwitchLink(Link) then
        begin
          Link.TargetPath := ExpandConstant('{app}\SwitchBrowser.exe');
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

// Runs the installed program and waits for it.
procedure RunApp(Params: String);
var
  Code: Integer;
begin
  if Exec(ExpandConstant('{app}\SwitchBrowser.exe'), Params, '', SW_SHOW, ewWaitUntilTerminated, Code) then
    Log('SwitchBrowser.exe ' + Params + ': exit code ' + IntToStr(Code))
  else
    Log('Could not run SwitchBrowser.exe ' + Params);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Code: Integer;
begin
#ifndef Preview
  if CurStep = ssPostInstall then
  begin
    UpdatePins();
    // Registers fast switching; links start with the browser that is the default now.
    RunApp('--register');
    UpdateIcon();
    // Browsers stop asking to be default: one Windows admin prompt, if not done already.
    // A silent update leaves this to What's new.
    if not WizardSilent() then
      RunApp('--quiet-browsers-on');
    // An update from 1.x, also a silent one: What's new, once. Started last, when
    // registering and the icons are done.
    if FromVersion1() then
      if not Exec(ExpandConstant('{app}\SwitchBrowser.exe'), '--whats-new', '', SW_SHOW, ewNoWait, Code) then
        Log('Could not start What''s new.');
  end;
#endif
end;
