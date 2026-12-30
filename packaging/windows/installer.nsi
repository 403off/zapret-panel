; Zapret Panel - Windows x64 installer (NSIS 3)
; Build from repo root:
;   makensis packaging\windows\installer.nsi
; (NSIS resolves relative paths below against this script's directory.)

Unicode true
SetCompressor /SOLID lzma

!include "MUI2.nsh"
!include "x64.nsh"
!include "FileFunc.nsh"

!define PRODUCT_NAME "Zapret Panel"
!define PRODUCT_VERSION "1.0.0"
!define PRODUCT_PUBLISHER "Zapret Panel"
!define PRODUCT_EXE "zapret-panel.exe"
!define PRODUCT_SERVICE "zapret-panel"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZapretPanel"
!define APP_DIR "$APPDATA\zapret-panel"

Name "${PRODUCT_NAME} ${PRODUCT_VERSION}"
OutFile "..\..\dist\Zapret-Panel-Setup-${PRODUCT_VERSION}-x64.exe"
InstallDir "$PROGRAMFILES64\${PRODUCT_NAME}"
InstallDirRegKey HKLM "${UNINST_KEY}" "InstallLocation"
RequestExecutionLevel admin

VIProductVersion "1.0.0.0"
VIAddVersionKey /LANG=1033 "ProductName" "${PRODUCT_NAME}"
VIAddVersionKey /LANG=1033 "ProductVersion" "${PRODUCT_VERSION}"
VIAddVersionKey /LANG=1033 "FileVersion" "${PRODUCT_VERSION}"
VIAddVersionKey /LANG=1033 "FileDescription" "${PRODUCT_NAME} Setup"
VIAddVersionKey /LANG=1033 "CompanyName" "${PRODUCT_PUBLISHER}"
VIAddVersionKey /LANG=1033 "LegalCopyright" "MIT License"

!define MUI_ICON "..\..\assets\icon.ico"
!define MUI_UNICON "..\..\assets\icon.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${PRODUCT_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Launch ${PRODUCT_NAME}"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "..\..\LICENSE"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "Russian"
!insertmacro MUI_LANGUAGE "English"

Function .onInit
  ; This build ships only an x64 payload.
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP|MB_OK "${PRODUCT_NAME} requires 64-bit Windows."
    Abort
  ${EndIf}
  SetRegView 64
FunctionEnd

Function un.onInit
  SetRegView 64
FunctionEnd

; Search (and the Start menu's app list) caches extracted app icons per exe path
; under AppIconCache. An in-place upgrade keeps the same exe path, so the old
; icon would otherwise survive the update. Drop our cached entries so the shell
; re-extracts the icon from the freshly installed binaries.
!macro PURGE_STALE_ICON_CACHE
  FindFirst $0 $1 "$LOCALAPPDATA\Packages\Microsoft.Windows.Search_cw5n1h2txyewy\LocalState\AppIconCache\100\*Zapret Panel*"
  zapret_icon_cache_loop_1:
    StrCmp $1 "" zapret_icon_cache_done_1
    Delete "$LOCALAPPDATA\Packages\Microsoft.Windows.Search_cw5n1h2txyewy\LocalState\AppIconCache\100\$1"
    FindNext $0 $1
    Goto zapret_icon_cache_loop_1
  zapret_icon_cache_done_1:
  FindClose $0
  FindFirst $0 $1 "$LOCALAPPDATA\Packages\Microsoft.Windows.Search_cw5n1h2txyewy\LocalState\AppIconCache\100\*zapret-panel*"
  zapret_icon_cache_loop_2:
    StrCmp $1 "" zapret_icon_cache_done_2
    Delete "$LOCALAPPDATA\Packages\Microsoft.Windows.Search_cw5n1h2txyewy\LocalState\AppIconCache\100\$1"
    FindNext $0 $1
    Goto zapret_icon_cache_loop_2
  zapret_icon_cache_done_2:
  FindClose $0
!macroend

; Stop a running instance or service before replacing files.
!macro STOP_APP
  nsExec::ExecToLog '"$SYSDIR\taskkill.exe" /IM "${PRODUCT_EXE}" /F'
  Pop $0
  nsExec::ExecToLog '"$SYSDIR\sc.exe" stop "${PRODUCT_SERVICE}"'
  Pop $0
!macroend

Section "${PRODUCT_NAME} (required)" SecMain
  SectionIn RO
  SetOutPath "$INSTDIR"
  SetOverwrite on

  !insertmacro STOP_APP
  ; Give the process/service a moment to release the executable.
  Sleep 800

  File "..\..\dist\${PRODUCT_EXE}"
  File "..\..\LICENSE"
  File "..\..\NOTICE.md"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  !insertmacro PURGE_STALE_ICON_CACHE

  WriteRegStr HKLM "${UNINST_KEY}" "DisplayName" "${PRODUCT_NAME}"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayVersion" "${PRODUCT_VERSION}"
  WriteRegStr HKLM "${UNINST_KEY}" "Publisher" "${PRODUCT_PUBLISHER}"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\${PRODUCT_EXE}"
  WriteRegStr HKLM "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UNINST_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKLM "${UNINST_KEY}" "EstimatedSize" "$0"

  SetShellVarContext all
  CreateDirectory "$SMPROGRAMS\${PRODUCT_NAME}"
  CreateShortcut "$SMPROGRAMS\${PRODUCT_NAME}\${PRODUCT_NAME}.lnk" "$INSTDIR\${PRODUCT_EXE}"
  CreateShortcut "$SMPROGRAMS\${PRODUCT_NAME}\Uninstall ${PRODUCT_NAME}.lnk" "$INSTDIR\Uninstall.exe"
  SetShellVarContext current
SectionEnd

Section "Desktop shortcut" SecDesktop
  SetShellVarContext all
  CreateShortcut "$DESKTOP\${PRODUCT_NAME}.lnk" "$INSTDIR\${PRODUCT_EXE}"
  SetShellVarContext current
SectionEnd

Section "Uninstall"
  !insertmacro STOP_APP
  Sleep 800

  Delete "$INSTDIR\${PRODUCT_EXE}"
  Delete "$INSTDIR\LICENSE"
  Delete "$INSTDIR\NOTICE.md"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"

  SetShellVarContext all
  Delete "$SMPROGRAMS\${PRODUCT_NAME}\${PRODUCT_NAME}.lnk"
  Delete "$SMPROGRAMS\${PRODUCT_NAME}\Uninstall ${PRODUCT_NAME}.lnk"
  RMDir "$SMPROGRAMS\${PRODUCT_NAME}"
  Delete "$DESKTOP\${PRODUCT_NAME}.lnk"
  SetShellVarContext current
  !insertmacro PURGE_STALE_ICON_CACHE

  DeleteRegKey HKLM "${UNINST_KEY}"

  ; Optional: service and per-user/machine data. Silent uninstall keeps data.
  ReadEnvStr $R0 "PROGRAMDATA"
  StrCpy $R0 "$R0\zapret-panel"
  IfSilent doneRemovingData
  MessageBox MB_ICONQUESTION|MB_YESNO "Also remove the ${PRODUCT_NAME} Windows service and its data folders ($APPDATA\zapret-panel and $R0)?" IDNO doneRemovingData
  Call un.RemoveData
  doneRemovingData:
SectionEnd

Function un.RemoveData
  ReadEnvStr $R0 "PROGRAMDATA"
  StrCpy $R0 "$R0\zapret-panel"
  nsExec::ExecToLog '"$SYSDIR\sc.exe" stop "${PRODUCT_SERVICE}"'
  Pop $0
  nsExec::ExecToLog '"$SYSDIR\sc.exe" delete "${PRODUCT_SERVICE}"'
  Pop $0
  RMDir /r "${APP_DIR}"
  RMDir /r "$R0"
FunctionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecMain} "Installs ${PRODUCT_NAME} ${PRODUCT_VERSION} (requires administrator rights)."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "Adds a ${PRODUCT_NAME} shortcut to the desktop."
!insertmacro MUI_FUNCTION_DESCRIPTION_END
