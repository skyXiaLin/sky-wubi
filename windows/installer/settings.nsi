Unicode true
SetCompressor /SOLID lzma
!include common.nsh
Name "sky五笔·${MODE}"
OutFile "${OUTDIR}\SkyWubi-${MODE}.exe"
RequestExecutionLevel user
SilentInstall silent
Icon "${STAGE}\sky-wubi.ico"
VIProductVersion "1.2.6.0"
VIAddVersionKey "ProductName" "sky五笔 Windows 配置工具"
VIAddVersionKey "FileDescription" "sky五笔 ${MODE}"
VIAddVersionKey "FileVersion" "1.2.6"
VIAddVersionKey "LegalCopyright" "MIT; Rime/Weasel retain their licenses"

Section
  ReadINIStr $0 "${STATE}" "sky" "owner"
  ${If} $0 != "sky-wubi-windows"
    MessageBox MB_OK|MB_ICONSTOP "尚未安装此账户的 sky五笔，未修改任何配置。"
    SetErrorLevel 1
    Quit
  ${EndIf}
  ReadRegStr $0 HKCU "${RIMEKEY}" "RimeUserDir"
  ${If} $0 != "${DATA}"
    MessageBox MB_OK|MB_ICONSTOP "当前 Rime 用户目录不是 sky五笔。为保护其他方案，未作修改。请重新运行 sky五笔安装器。"
    SetErrorLevel 1
    Quit
  ${EndIf}
  Call FindWeasel
  ${If} $WeaselRoot == ""
    MessageBox MB_OK|MB_ICONSTOP "未找到小狼毫，请重新安装底座。"
    SetErrorLevel 1
    Quit
  ${EndIf}
!if "${MODE}" == "LearningOn"
  MessageBox MB_YESNO|MB_DEFBUTTON2|MB_ICONEXCLAMATION "启用本地学习？$\r$\n常用词、频率以及敏感词都可能保存在本机。不会上传词库。$\r$\n请先完成当前输入，再点“是”。" IDYES apply
!else if "${MODE}" == "LearningOff"
  MessageBox MB_YESNO|MB_DEFBUTTON2|MB_ICONQUESTION "关闭本地学习？已有学习词保留在本机，不会删除。请先完成当前输入。" IDYES apply
!else
  MessageBox MB_YESNO|MB_DEFBUTTON2|MB_ICONQUESTION "恢复安装 sky五笔之前的 Rime 用户目录？$\r$\n不会删除 sky五笔或原来的词库。请先完成当前输入。" IDYES apply
!endif
  Quit
apply:
  ExecWait '"$WeaselRoot\WeaselServer.exe" /quit'
!if "${MODE}" == "Restore"
  !insertmacro RestoreRegistry "settings"
!else
  CopyFiles /SILENT "${DATA}\sky_learning.yaml" "${DATA}\sky_learning.before-settings.yaml"
  SetOutPath "${DATA}"
!if "${MODE}" == "LearningOn"
  File /oname=sky_learning.yaml "${STAGE}\config\learning-on.yaml"
!else
  File /oname=sky_learning.yaml "${STAGE}\config\learning-off.yaml"
!endif
  Call InvalidateSchemas
  ExecWait '"$WeaselRoot\WeaselDeployer.exe" /deploy' $3
  ${If} $3 != 0
    CopyFiles /SILENT "${DATA}\sky_learning.before-settings.yaml" "${DATA}\sky_learning.yaml"
    Call InvalidateSchemas
    ExecWait '"$WeaselRoot\WeaselDeployer.exe" /deploy'
    Exec '"$WeaselRoot\WeaselServer.exe"'
    MessageBox MB_OK|MB_ICONSTOP "部署失败，已尝试恢复原配置。请检查小狼毫部署日志；不要公开包含私人内容的日志。"
    SetErrorLevel 1
    Quit
  ${EndIf}
!endif
  Exec '"$WeaselRoot\WeaselServer.exe"'
  MessageBox MB_OK "已完成。若当前应用尚未刷新，请切换到其他输入法再切回来。"
SectionEnd
