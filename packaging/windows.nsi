; Installer for Windows. Installs for one person only, so no administrator is needed.
; makensis packaging/windows.nsi   (expects the exported game in build/windows and build/icon.ico)
Unicode true
!include "MUI2.nsh"
!define GAME "Game of the Alps"
!define UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\DieEidgenossen"

Name "${GAME}"
OutFile "..\build\out\Game-of-the-Alps-Windows-Setup.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\${GAME}"
InstallDirRegKey HKCU "Software\DieEidgenossen" "folder"
SetCompressor zlib

!define MUI_ICON "..\build\icon.ico"
!define MUI_UNICON "..\build\icon.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\DieEidgenossen.exe"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "German"

Section
  SetOutPath "$INSTDIR"
  File "..\build\windows\*.*"
  File "..\build\icon.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  ; The name until version 0.2.0.
  Delete "$SMPROGRAMS\Die Eidgenossen.lnk"
  Delete "$DESKTOP\Die Eidgenossen.lnk"
  CreateShortcut "$SMPROGRAMS\${GAME}.lnk" "$INSTDIR\DieEidgenossen.exe" "" "$INSTDIR\icon.ico"
  CreateShortcut "$DESKTOP\${GAME}.lnk" "$INSTDIR\DieEidgenossen.exe" "" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "Software\DieEidgenossen" "folder" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayName" "${GAME}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "${UNINSTALL}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
SectionEnd

; Only what was installed goes, by name: the folder may hold other things. Saved games stay.
Section "Uninstall"
  Delete "$INSTDIR\DieEidgenossen.exe"
  Delete "$INSTDIR\DieEidgenossen.pck"
  Delete "$INSTDIR\D3D12Core.dll"
  Delete "$INSTDIR\d3d12SDKLayers.dll"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\LICENSE.txt"
  Delete "$INSTDIR\CREDITS.md"
  Delete "$INSTDIR\GODOT_LICENCES.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${GAME}.lnk"
  Delete "$DESKTOP\${GAME}.lnk"
  DeleteRegKey HKCU "${UNINSTALL}"
  DeleteRegKey HKCU "Software\DieEidgenossen"
SectionEnd
