; plankton.nsi - the Plankton setup program
;
;   makensis -DSRC=path\to\Plankton plankton.nsi

Unicode true
!include "MUI2.nsh"

!ifndef SRC
  !define SRC "..\out\Plankton"
!endif
!ifndef VERSION
  !define VERSION "1.0.1"
!endif

Name "Plankton ${VERSION}"
OutFile "plankton-${VERSION}-setup.exe"
InstallDir "$PROGRAMFILES64\Plankton"
InstallDirRegKey HKLM "Software\Plankton" "InstallDir"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
BrandingText "Plankton ${VERSION}"

!define MUI_ICON "..\res\plankton.ico"
!define MUI_UNICON "..\res\plankton.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "wizard.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "wizard.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "header.bmp"
!define MUI_HEADERIMAGE_RIGHT
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\plankton.exe"
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\readme.txt"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${SRC}\docs\licences.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Plankton"
VIAddVersionKey "CompanyName" "vanishingcrystals"
VIAddVersionKey "LegalCopyright" "Copyright © 2026 vanishingcrystals"
VIAddVersionKey "FileDescription" "Plankton setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"

Section "Plankton"
  SetOutPath "$INSTDIR"
  File /r "${SRC}\*.*"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateDirectory "$SMPROGRAMS\Plankton"
  CreateShortcut "$SMPROGRAMS\Plankton\Plankton.lnk" "$INSTDIR\plankton.exe"
  CreateShortcut "$SMPROGRAMS\Plankton\Read me.lnk" "$INSTDIR\readme.txt"
  WriteRegStr HKLM "Software\Plankton" "InstallDir" "$INSTDIR"
  ; .kbp files open in Plankton
  WriteRegStr HKCR ".kbp" "" "Plankton.Project"
  WriteRegStr HKCR "Plankton.Project" "" "Plankton project"
  WriteRegStr HKCR "Plankton.Project\DefaultIcon" "" "$INSTDIR\plankton.exe,0"
  WriteRegStr HKCR "Plankton.Project\shell\open\command" "" '"$INSTDIR\plankton.exe" "%1"'
  !define UNINST "Software\Microsoft\Windows\CurrentVersion\Uninstall\Plankton"
  WriteRegStr HKLM "${UNINST}" "DisplayName" "Plankton ${VERSION}"
  WriteRegStr HKLM "${UNINST}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${UNINST}" "Publisher" "vanishingcrystals"
  WriteRegStr HKLM "${UNINST}" "DisplayIcon" "$INSTDIR\plankton.exe"
  WriteRegStr HKLM "${UNINST}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKLM "${UNINST}" "InstallLocation" "$INSTDIR"
  WriteRegDWORD HKLM "${UNINST}" "NoModify" 1
  WriteRegDWORD HKLM "${UNINST}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  ; the user's settings in %APPDATA%\Plankton are left alone
  RMDir /r "$INSTDIR\bin"
  RMDir /r "$INSTDIR\tcc"
  RMDir /r "$INSTDIR\gdb"
  RMDir /r "$INSTDIR\zelle"
  RMDir /r "$INSTDIR\templates"
  RMDir /r "$INSTDIR\examples"
  RMDir /r "$INSTDIR\docs"
  Delete "$INSTDIR\plankton.exe"
  Delete "$INSTDIR\readme.txt"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\Plankton\*.lnk"
  RMDir "$SMPROGRAMS\Plankton"
  DeleteRegKey HKCR "Plankton.Project"
  DeleteRegKey HKCR ".kbp"
  DeleteRegKey HKLM "Software\Plankton"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\Plankton"
SectionEnd
