Unicode true
SetCompressor /SOLID lzma
!include MUI2.nsh
!include nsDialogs.nsh
!include common.nsh
Name "sky五笔 Windows 1.2.6"
OutFile "${OUTDIR}\sky-wubi-windows-1.2.6-setup.exe"
InstallDir "$LOCALAPPDATA\Programs\SkyWubi"
RequestExecutionLevel user
!define MUI_ICON "${STAGE}\sky-wubi.ico"
!define MUI_UNICON "${STAGE}\sky-wubi.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TEXT "纯五笔／纯拼音／混合输入，内置现代词组与拼音整句，Shift 切换中英文。$\r$\n$\r$\n底座为官方小狼毫 0.18.0；系统输入法列表仍显示“小狼毫”，输入方案名为 sky五笔。$\r$\n$\r$\n目标：Windows 8.1 / 10 / 11，Intel 或 AMD 的 x86/x64。未经全面实机验证。$\r$\n$\r$\n安装器未签名，不要关闭 Windows 安全保护。请先保存工作。"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${STAGE}\NOTICE.txt"
Page custom ConfirmPage ConfirmLeave
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TEXT "sky五笔配置部署完成。$\r$\n$\r$\n首次安装底座后，请保存工作并注销重登（或重启），在 Windows 输入法列表选择“小狼毫”。$\r$\n$\r$\n基础词库已内置；本地学习默认关闭。中文状态按 Ctrl+反引号或 F4 选择纯五笔、纯拼音、混合输入。开始菜单可开启/关闭学习或恢复原 Rime 配置。$\r$\n$\r$\n本程序不会自动注销或重启。"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"
VIProductVersion "1.2.6.0"
VIAddVersionKey "ProductName" "sky五笔 Windows 离线套件"
VIAddVersionKey "FileDescription" "sky五笔 Windows 离线安装套件（小狼毫底座）"
VIAddVersionKey "FileVersion" "1.2.6"
VIAddVersionKey "LegalCopyright" "MIT wrapper; Weasel GPL-3.0; dictionary licenses included"
Var Agree
Var NeedBase
Var HadUserDir
Var PreviousUserDir
Var HadUpdate
Var PreviousUpdate
Var BackupDir
!macro InstallStage TEXT
  FileOpen $9 "$TEMP\sky-wubi-install-status.txt" w
  FileWrite $9 "${TEXT}$\r$\n"
  FileClose $9
!macroend

Function RollbackCurrent
  ; Restore this installation's snapshot, not the historical pre-Sky directory.
  CopyFiles /SILENT "$BackupDir\*.yaml" "${DATA}"
  ${If} $HadUserDir == "1"
    WriteRegStr HKCU "${RIMEKEY}" "RimeUserDir" "$PreviousUserDir"
  ${Else}
    DeleteRegValue HKCU "${RIMEKEY}" "RimeUserDir"
  ${EndIf}
  ${If} $HadUpdate == "1"
    WriteRegStr HKCU "${RIMEKEY}\Updates" "CheckForUpdates" "$PreviousUpdate"
  ${Else}
    DeleteRegValue HKCU "${RIMEKEY}\Updates" "CheckForUpdates"
  ${EndIf}
  Call InvalidateSchemas
  ExecWait '"$WeaselRoot\WeaselDeployer.exe" /deploy'
  Exec '"$WeaselRoot\WeaselServer.exe"'
FunctionEnd

Function .onInit
  !insertmacro InstallStage "initializing"
  ${IfNot} ${AtLeastWin8.1}
    MessageBox MB_OK|MB_ICONSTOP "此版本要求 Windows 8.1 或更新系统；Windows 7/8 不受支持。" /SD IDOK
    SetErrorLevel 1
    Quit
  ${EndIf}
  ${If} ${IsNativeARM64}
    MessageBox MB_OK|MB_ICONSTOP "本套件暂以 Intel/AMD x86/x64 为目标，ARM64 尚未验证。" /SD IDOK
    SetErrorLevel 1
    Quit
  ${EndIf}
  SetShellVarContext current
  ReadINIStr $0 "${STATE}" "sky" "owner"
  ${If} $0 != "sky-wubi-windows"
    FindFirst $1 $2 "${DATA}\*"
check_destination:
    ${If} $2 != ""
      ${If} $2 != "."
      ${AndIf} $2 != ".."
        FindClose $1
        MessageBox MB_OK|MB_ICONSTOP "SkyWubi 数据目录已有非本套件管理的文件，已停止。请先自行备份并换名。" /SD IDOK
        SetErrorLevel 1
        Quit
      ${EndIf}
      FindNext $1 $2
      Goto check_destination
    ${EndIf}
    FindClose $1
  ${EndIf}
  Call FindWeasel
  StrCpy $NeedBase "0"
  ${If} $WeaselRoot == ""
    StrCpy $NeedBase "1"
  ${Else}
    ${GetFileVersion} "$WeaselRoot\WeaselServer.exe" $0
    ${VersionCompare} "$0" "0.18.0.0" $1
    ${If} $1 == "2"
      StrCpy $NeedBase "1"
    ${EndIf}
  ${EndIf}
  ClearErrors
  ReadRegStr $PreviousUserDir HKCU "${RIMEKEY}" "RimeUserDir"
  StrCpy $HadUserDir "1"
  ${If} ${Errors}
    StrCpy $HadUserDir "0"
  ${EndIf}
  ClearErrors
  ReadRegStr $PreviousUpdate HKCU "${RIMEKEY}\Updates" "CheckForUpdates"
  StrCpy $HadUpdate "1"
  ${If} ${Errors}
    StrCpy $HadUpdate "0"
  ${EndIf}
  IfSilent 0 done_init
  ; Silent mode is for fresh disposable test machines only. Never take over existing Rime.
  ${If} $WeaselRoot != ""
    SetErrorLevel 2
    Quit
  ${EndIf}
done_init:
FunctionEnd

Function ConfirmPage
  nsDialogs::Create 1018
  Pop $0
  ${NSD_CreateLabel} 0 0 100% 55u "将当前用户的 Rime 切换到独立目录：$\r$\n${DATA}$\r$\n$\r$\n已有 Rime 目录和学习词库不删除、不迁移；原路径将记录用于恢复。升级 sky五笔会备份方案文件，并将学习重置为关闭。"
  Pop $0
  ${NSD_CreateCheckbox} 0 65u 100% 35u "我已保存当前输入，同意切换到 sky五笔配置（可恢复）。"
  Pop $Agree
  ${NSD_CreateLabel} 0 110u 100% 35u "没有底座或版本较旧时会打开内置官方小狼毫安装器，可能提示管理员授权。请按正常向导安装，并关闭自动更新选项。"
  Pop $0
  nsDialogs::Show
FunctionEnd

Function ConfirmLeave
  ${NSD_GetState} $Agree $0
  ${If} $0 != ${BST_CHECKED}
    MessageBox MB_OK "请阅读并勾选同意，或取消安装。" /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Section "sky五笔"
  SetOutPath "$INSTDIR"
  File "${STAGE}\NOTICE.txt"
  File "${STAGE}\README.txt"
  File "${STAGE}\sky-wubi.ico"
  File "${OUTDIR}\SkyWubi-LearningOn.exe"
  File "${OUTDIR}\SkyWubi-LearningOff.exe"
  File "${OUTDIR}\SkyWubi-Restore.exe"
  SetOutPath "$INSTDIR\Licenses"
  File "${STAGE}\Licenses\*"
  ${If} $NeedBase == "1"
    !insertmacro InstallStage "installing-upstream-base"
    SetOutPath "$INSTDIR\Upstream"
    File "${VENDOR}\weasel-0.18.0.0-installer.exe"
    ClearErrors
    IfSilent silent_base
    ExecShellWait "open" "$INSTDIR\Upstream\weasel-0.18.0.0-installer.exe" "" SW_SHOWNORMAL
    Goto base_finished
silent_base:
    ExecShellWait "open" "$INSTDIR\Upstream\weasel-0.18.0.0-installer.exe" "/S" SW_SHOWNORMAL
base_finished:
    ; ExecShellWait has no exit-code output parameter. Check launch errors,
    ; then validate the registered installation and its file version below.
    ${If} ${Errors}
      !insertmacro InstallStage "upstream-launch-failed"
      MessageBox MB_OK|MB_ICONSTOP "底座安装未成功或已取消，未切换 sky五笔配置。" /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    Call FindWeasel
  ${EndIf}
  ${If} $WeaselRoot == ""
    !insertmacro InstallStage "upstream-base-not-found"
    MessageBox MB_OK|MB_ICONSTOP "未检测到完整的小狼毫安装；配置未切换。" /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}
  ${GetFileVersion} "$WeaselRoot\WeaselServer.exe" $0
  ${VersionCompare} "$0" "0.18.0.0" $1
  ${If} $1 == "2"
    !insertmacro InstallStage "upstream-version-too-old"
    MessageBox MB_OK|MB_ICONSTOP "需要小狼毫 0.18.0 或更新版本；配置未切换。请完成底座升级后重试。" /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}
  CreateDirectory "${DATA}"
  ReadINIStr $0 "${STATE}" "sky" "owner"
  ${If} $0 != "sky-wubi-windows"
    ; An unowned existing destination may contain private data: never adopt it.
    IfFileExists "${DATA}\default.yaml" unsafe_destination
    IfFileExists "${DATA}\wubi86.dict.yaml" unsafe_destination
    WriteINIStr "${STATE}" "sky" "owner" "sky-wubi-windows"
  ${EndIf}
  ${If} $PreviousUserDir != "${DATA}"
    WriteINIStr "${STATE}" "previous" "had_userdir" "$HadUserDir"
    WriteINIStr "${STATE}" "previous" "userdir" "$PreviousUserDir"
    WriteINIStr "${STATE}" "previous" "had_update" "$HadUpdate"
    WriteINIStr "${STATE}" "previous" "update" "$PreviousUpdate"
  ${EndIf}
  ExecWait '"$WeaselRoot\WeaselServer.exe" /quit'
  ${GetTime} "" "L" $0 $1 $2 $3 $4 $5 $6
  StrCpy $BackupDir "${DATA}\backups\$2-$1-$0-$4$5$6"
  CreateDirectory "$BackupDir"
  CopyFiles /SILENT "${DATA}\*.yaml" "$BackupDir"
  SetOutPath "${DATA}"
  File "${STAGE}\data\*.yaml"
  File "${STAGE}\data\*.lua"
  File /r "${STAGE}\data\lua"
  File "${STAGE}\data\*.tsv"
  File "${STAGE}\sky-wubi.ico"
  WriteRegStr HKCU "${RIMEKEY}" "RimeUserDir" "${DATA}"
  WriteRegStr HKCU "${RIMEKEY}\Updates" "CheckForUpdates" "0"
  Call InvalidateSchemas
  ExecWait '"$WeaselRoot\WeaselDeployer.exe" /deploy' $0
  !insertmacro InstallStage "deploy-exit=$0"
  ${If} $0 != 0
    Call RollbackCurrent
    MessageBox MB_OK|MB_ICONSTOP "sky五笔部署失败，已尝试恢复原用户目录。数据和备份均保留，请检查部署日志。" /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}
  IfFileExists "${DATA}\build\qingwubi.schema.yaml" 0 deploy_missing
  IfFileExists "${DATA}\build\qing_wubi_only.schema.yaml" 0 deploy_missing
  IfFileExists "${DATA}\build\qing_pinyin_only.schema.yaml" 0 deploy_missing
  IfFileExists "${DATA}\build\wubi86.table.bin" 0 deploy_missing
  IfFileExists "${DATA}\build\pinyin_simp.table.bin" 0 deploy_missing
  Exec '"$WeaselRoot\WeaselServer.exe"'
  WriteINIStr "${STATE}" "sky" "version" "1.2.6"
  !insertmacro InstallStage "complete"
  WriteUninstaller "$INSTDIR\Uninstall-SkyWubi.exe"
  CreateDirectory "$SMPROGRAMS\sky五笔"
  CreateShortCut "$SMPROGRAMS\sky五笔\使用说明.lnk" "$INSTDIR\README.txt"
  CreateShortCut "$SMPROGRAMS\sky五笔\启用本地学习.lnk" "$INSTDIR\SkyWubi-LearningOn.exe"
  CreateShortCut "$SMPROGRAMS\sky五笔\关闭本地学习.lnk" "$INSTDIR\SkyWubi-LearningOff.exe"
  CreateShortCut "$SMPROGRAMS\sky五笔\恢复原Rime配置.lnk" "$INSTDIR\SkyWubi-Restore.exe"
  CreateShortCut "$SMPROGRAMS\sky五笔\卸载sky五笔套件.lnk" "$INSTDIR\Uninstall-SkyWubi.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SkyWubi" "DisplayName" "sky五笔 Windows 1.2.6"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SkyWubi" "DisplayVersion" "1.2.6"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SkyWubi" "UninstallString" '$\"$INSTDIR\Uninstall-SkyWubi.exe$\"'
  Goto section_done
unsafe_destination:
  MessageBox MB_OK|MB_ICONSTOP "目标目录已有非本套件管理的文件，已停止安装，未覆盖这些文件。" /SD IDOK
  SetErrorLevel 1
  Abort
deploy_missing:
  !insertmacro InstallStage "deployed-files-missing"
  Call RollbackCurrent
  MessageBox MB_OK|MB_ICONSTOP "未生成完整词库，已尝试恢复原 Rime 用户目录。不要把这次安装视为成功。" /SD IDOK
  SetErrorLevel 1
  Abort
section_done:
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  !insertmacro RestoreRegistry "uninstall"
  ; Preserve all dictionaries and backups, and preserve the shared Weasel installation.
  Delete "$INSTDIR\SkyWubi-LearningOn.exe"
  Delete "$INSTDIR\SkyWubi-LearningOff.exe"
  Delete "$INSTDIR\SkyWubi-Restore.exe"
  Delete "$INSTDIR\Uninstall-SkyWubi.exe"
  Delete "$INSTDIR\README.txt"
  Delete "$INSTDIR\NOTICE.txt"
  Delete "$INSTDIR\sky-wubi.ico"
  Delete "$INSTDIR\Upstream\weasel-0.18.0.0-installer.exe"
  RMDir "$INSTDIR\Upstream"
  Delete "$SMPROGRAMS\sky五笔\使用说明.lnk"
  Delete "$SMPROGRAMS\sky五笔\启用本地学习.lnk"
  Delete "$SMPROGRAMS\sky五笔\关闭本地学习.lnk"
  Delete "$SMPROGRAMS\sky五笔\恢复原Rime配置.lnk"
  Delete "$SMPROGRAMS\sky五笔\卸载sky五笔套件.lnk"
  RMDir "$SMPROGRAMS\sky五笔"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SkyWubi"
  MessageBox MB_OK "sky五笔配置工具已移除，原 Rime 目录已尝试恢复。$\r$\n学习词库、备份和许可证保留在本机，小狼毫底座未卸载。$\r$\n请保存工作并注销重登。" /SD IDOK
SectionEnd
