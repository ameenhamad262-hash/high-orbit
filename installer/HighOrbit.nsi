; High Orbit - Windows installer (NSIS 3)
; One file: installs the game for the current user (no administrator rights needed), adds Start menu and desktop
; shortcuts and an uninstaller (Settings > Apps), then offers to start the game.
; Build:  makensis HighOrbit.nsi              -> x64 installer   (from ..\build\HighOrbit\)
;         makensis -DARCH=arm64 HighOrbit.nsi  -> Windows on ARM installer (from ..\build\HighOrbit-arm64\,
;                                                 which also holds override.cfg: Direct3D 12 first on Snapdragon)

Unicode true
SetCompressor /SOLID lzma
SetCompressorDictSize 64

!define APP      "High Orbit"
!define VERSION  "1.2"
!define PUBLISHER "Ameen Yousuf Taher"
!define EXE      "HighOrbit.exe"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\HighOrbit"
!ifdef ARCH
  !define SRC    "..\build\HighOrbit-${ARCH}"
  !define SUFFIX "-${ARCH}"
!else
  !define SRC    "..\build\HighOrbit"
  !define SUFFIX ""
!endif

Name "${APP}"
OutFile "..\build\HighOrbit-Setup-v${VERSION}${SUFFIX}.exe"
InstallDir "$LOCALAPPDATA\Programs\High Orbit"
InstallDirRegKey HKCU "Software\HighOrbit" "InstallDir"
RequestExecutionLevel user
BrandingText "${APP} ${VERSION}"

VIProductVersion "1.1.0.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "FileDescription" "${APP} Setup"
VIAddVersionKey "CompanyName" "${PUBLISHER}"
VIAddVersionKey "LegalCopyright" "Copyright (c) 2026 ${PUBLISHER}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"

!include "MUI2.nsh"
!include "x64.nsh"
!include "LogicLib.nsh"
!define MUI_ICON "..\icon.ico"
!define MUI_UNICON "..\icon.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "HIGH ORBIT - Humanity's Last Stand"
!define MUI_WELCOMEPAGE_TEXT "This installs High Orbit ${VERSION} on your computer.$\r$\n$\r$\nCommand a 5 km orbital defence cruiser, then the 16 km supercarrier DAWNBREAKER, and at last the 35 km battle carrier PROMETHEUS and her twelve Titans - against an alien invasion, 800 km above a real-size planet and finally over the aliens' own world. Fifteen campaign missions (two of them in the cockpit of a fighter), skirmishes, free flight, and a map 1800 km across. Later versions install themselves from the title screen.$\r$\n$\r$\nNeeds 64-bit Windows 10 or 11 and a graphics card with Vulkan support.$\r$\n$\r$\nClick Next to continue."
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Play High Orbit now"
!define MUI_FINISHPAGE_SHOWREADME ""
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Put a shortcut on the desktop"
!define MUI_FINISHPAGE_SHOWREADME_FUNCTION DesktopShortcut

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${SRC}\LICENSE.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Section "High Orbit" SecMain
  SectionIn RO
  ; a clean install: an older version's files are removed first
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\HighOrbit.pck"
  SetOutPath "$INSTDIR"
  File "${SRC}\${EXE}"
  File "${SRC}\README.txt"
  File "${SRC}\LICENSE.txt"
  File "/oname=HighOrbit.ico" "..\icon.ico"
  Delete "$INSTDIR\override.cfg"
!ifdef ARCH
  File "${SRC}\override.cfg"
!endif
  WriteUninstaller "$INSTDIR\Uninstall High Orbit.exe"
  CreateDirectory "$SMPROGRAMS\High Orbit"
  CreateShortcut "$SMPROGRAMS\High Orbit\High Orbit.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\${EXE}" 0
  CreateShortcut "$SMPROGRAMS\High Orbit\Uninstall High Orbit.lnk" "$INSTDIR\Uninstall High Orbit.exe"
  WriteRegStr HKCU "Software\HighOrbit" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINST_KEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\HighOrbit.ico"
  WriteRegStr HKCU "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "UninstallString" '"$INSTDIR\Uninstall High Orbit.exe"'
  WriteRegStr HKCU "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall High Orbit.exe" /S'
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoRepair" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "EstimatedSize" 108000
SectionEnd

!ifdef ARCH
Function .onInit
  ${IfNot} ${IsNativeARM64}
    MessageBox MB_ICONEXCLAMATION|MB_OK "This is the Windows on ARM (Snapdragon) version of High Orbit.$\r$\n$\r$\nThis PC is not an ARM PC - please download HighOrbit-Setup-v${VERSION}.exe instead."
    Abort
  ${EndIf}
FunctionEnd
!endif

Function DesktopShortcut
  CreateShortcut "$DESKTOP\High Orbit.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\${EXE}" 0
FunctionEnd

Section "Uninstall"
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\README.txt"
  Delete "$INSTDIR\LICENSE.txt"
  Delete "$INSTDIR\HighOrbit.ico"
  Delete "$INSTDIR\override.cfg"
  Delete "$INSTDIR\Uninstall High Orbit.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\High Orbit\High Orbit.lnk"
  Delete "$SMPROGRAMS\High Orbit\Uninstall High Orbit.lnk"
  RMDir "$SMPROGRAMS\High Orbit"
  Delete "$DESKTOP\High Orbit.lnk"
  DeleteRegKey HKCU "${UNINST_KEY}"
  DeleteRegKey HKCU "Software\HighOrbit"
  ; campaign progress and settings (%APPDATA%\Godot\app_userdata\High Orbit) are kept, so a reinstall carries on
SectionEnd
