; Hopper Recovery – Windows installer (Inno Setup 6)
; Build:  ISCC /DAppVersion=0.1.0 installer\windows\hopper_recovery.iss
; Expects the Flutter release build in build\windows\x64\runner\Release

#define AppName "Hopper Recovery"
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#define SourceDir "..\..\build\windows\x64\runner\Release"
#define Art "..\..\assets\branding"

[Setup]
AppId={{5E7D2B41-8C3A-4F6E-A1D9-3B0C7E52F846}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Hopper
AppComments=SD card health checks and footage recovery
VersionInfoVersion={#AppVersion}
VersionInfoDescription=Hopper Setup
DefaultDirName={autopf}\Hopper Recovery
DefaultGroupName=Hopper Recovery
DisableProgramGroupPage=yes
DisableWelcomePage=no
OutputDir=..\..\dist
OutputBaseFilename=Hopper-Recovery-Setup-{#AppVersion}
SetupIconFile={#Art}\app_icon.ico
UninstallDisplayIcon={app}\hopper_recovery.exe
UninstallDisplayName=Hopper Recovery
WizardStyle=modern
WizardSizePercent=110
WizardImageFile={#Art}\wizard_164.bmp,{#Art}\wizard_246.bmp,{#Art}\wizard_328.bmp
WizardSmallImageFile={#Art}\wizard_small_55.bmp,{#Art}\wizard_small_83.bmp,{#Art}\wizard_small_110.bmp
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Messages]
WelcomeLabel1=Welcome to Hopper Recovery
WelcomeLabel2=Hopper Recovery checks SD cards and gets lost footage back.%n%n  1.  Put the card in (lock switch down if it has one)%n  2.  Choose where the copies go%n  3.  Press the big orange button%n%nIt only ever reads the card. Nothing is written to it.%n%nClick Next to install Hopper Recovery {#AppVersion}.
FinishedHeadingLabel=Hopper Recovery is ready to go
FinishedLabel=Put a card in and open Hopper Recovery.%n%nReading a card needs an admin to say yes once each time, so Windows will ask.
ClickFinish=Click Finish to close Setup.

[Tasks]
Name: "desktopicon"; Description: "Put a Hopper Recovery shortcut on the desktop"; GroupDescription: "Shortcuts:"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Hopper Recovery"; Filename: "{app}\hopper_recovery.exe"; Comment: "Check SD cards and get lost footage back"
Name: "{autodesktop}\Hopper Recovery"; Filename: "{app}\hopper_recovery.exe"; Tasks: desktopicon; Comment: "Check SD cards and get lost footage back"

[Run]
Filename: "{app}\hopper_recovery.exe"; Description: "Open Hopper Recovery now"; Flags: nowait postinstall skipifsilent
; After an automatic update (silent install), reopen Hopper Recovery by itself.
Filename: "{app}\hopper_recovery.exe"; Flags: nowait; Check: WizardSilent
